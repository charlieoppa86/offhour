// firestore.rules 검사 (db.md 4절). `npm test`가 Firestore 에뮬레이터를 띄워 실행합니다.
// 앱·관리자 웹이 실제로 보내는 모양 그대로 써서, 규칙과 코드가 어긋나면 여기서 잡히게 합니다.
import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  collection,
  deleteDoc,
  deleteField,
  doc,
  getDoc,
  getDocs,
  query,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
  where,
  documentId,
  limit,
  orderBy,
  setLogLevel,
  writeBatch,
} from 'firebase/firestore';

// "거부되어야 하는" 검사마다 SDK가 PERMISSION_DENIED 경고를 찍어 결과가 묻히므로 끔
setLogLevel('silent');

let env;
/** 익명 로그인한 앱 사용자 */
const app = (uid = 'u1') => env.authenticatedContext(uid).firestore();
/** 관리자 (custom claim admin=true) */
const admin = () => env.authenticatedContext('boss', { admin: true }).firestore();
/** 로그인 전 */
const guest = () => env.unauthenticatedContext().firestore();

/** 규칙을 끄고 미리 넣어 둘 데이터 */
const seed = (fn) => env.withSecurityRulesDisabled((c) => fn(c.firestore()));

before(async () => {
  const [host, port] = (process.env.FIRESTORE_EMULATOR_HOST ?? '127.0.0.1:8080').split(':');
  env = await initializeTestEnvironment({
    projectId: 'demo-offhour',
    firestore: {
      rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'),
      host,
      port: Number(port),
    },
  });
});
beforeEach(() => env.clearFirestore());
after(() => env.cleanup());

describe('events: 공개된 행사만 읽기, 쓰기는 서버만', () => {
  beforeEach(() =>
    seed(async (db) => {
      await setDoc(doc(db, 'events/pub'), { status: 'published', title: '공개' });
      await setDoc(doc(db, 'events/hid'), { status: 'hidden', title: '숨김' });
      await setDoc(doc(db, 'events/del'), { status: 'deleted', title: '삭제' });
    }),
  );

  test('공개 행사 문서 읽기 (API-002 상세)', () =>
    assertSucceeds(getDoc(doc(guest(), 'events/pub'))));

  test('숨김·삭제·없는 행사는 거부 → 앱은 "찾을 수 없음"으로 처리', async () => {
    await assertFails(getDoc(doc(app(), 'events/hid')));
    await assertFails(getDoc(doc(app(), 'events/del')));
    await assertFails(getDoc(doc(app(), 'events/nope')));
  });

  test('목록 조회는 status == published 조건이 있어야 함', async () => {
    await assertSucceeds(
      getDocs(query(collection(app(), 'events'), where('status', '==', 'published'))),
    );
    await assertFails(getDocs(collection(app(), 'events')));
  });

  test('주의: documentId in 조회는 문서마다 검사 → 하나라도 숨김이면 전체 거부 (그래서 API-010은 한 건씩 읽음)', async () => {
    const q = (ids) =>
      query(
        collection(app(), 'events'),
        where(documentId(), 'in', ids),
        where('status', '==', 'published'),
      );
    await assertSucceeds(getDocs(q(['pub'])));
    await assertFails(getDocs(q(['pub', 'hid'])));
  });

  test('검색 (API-003): 조각 + 공개 + 종료일 늦은 순, 공개된 것만 나옴', async () => {
    await seed(async (db) => {
      await setDoc(doc(db, 'events/s1'), { status: 'published', searchTokens: ['성수', '수팝'], endDate: '2026-12-20' });
      await setDoc(doc(db, 'events/s2'), { status: 'hidden', searchTokens: ['성수'], endDate: '2026-12-25' });
    });
    // lib/features/search/search_providers.dart와 같은 조회
    const snap = await assertSucceeds(
      getDocs(
        query(
          collection(guest(), 'events'),
          where('searchTokens', 'array-contains', '성수'),
          where('status', '==', 'published'),
          orderBy('endDate', 'desc'),
          limit(20),
        ),
      ),
    );
    if (snap.docs.map((d) => d.id).join() !== 's1') throw new Error(snap.docs.map((d) => d.id).join());
    // 공개 조건을 빼면 거부
    await assertFails(
      getDocs(query(collection(guest(), 'events'), where('searchTokens', 'array-contains', '성수'))),
    );
  });

  test('관리자는 숨김·삭제 행사도 읽음 (수정 화면)', () =>
    assertSucceeds(getDoc(doc(admin(), 'events/hid'))));

  test('앱·관리자 모두 직접 쓰기 불가 (Cloud Functions만)', async () => {
    await assertFails(setDoc(doc(app(), 'events/new'), { status: 'published' }));
    await assertFails(setDoc(doc(admin(), 'events/new'), { status: 'published' }));
  });
});

describe('calendars · featured: 누구나 읽기, 쓰기 불가', () => {
  test('읽기 허용, 쓰기 거부', async () => {
    await assertSucceeds(getDoc(doc(guest(), 'calendars/2026-12')));
    await assertSucceeds(getDoc(doc(guest(), 'featured/2026-W51')));
    await assertFails(setDoc(doc(app(), 'calendars/2026-12'), { items: [] }));
  });
});

describe('rankings: 인기 순위 (FN-04), 누구나 읽기, 쓰기는 서버만', () => {
  test('읽기 허용, 앱 쓰기 거부', async () => {
    await assertSucceeds(getDoc(doc(guest(), 'rankings/popular')));
    await assertFails(setDoc(doc(app(), 'rankings/popular'), { items: [] }));
    await assertFails(setDoc(doc(guest(), 'rankings/popular'), { items: [] }));
  });
});

describe('users/{uid}/saves: 본인 찜만', () => {
  /** SavesController.toggle()이 쓰는 모양 */
  const save = (eventId = 'ev1') => ({
    eventId,
    title: '행사',
    category: 'popup',
    region: 'seongsu',
    startDate: '2026-12-01',
    endDate: '2026-12-20',
    imageUrl: '',
    savedAt: serverTimestamp(),
  });

  test('찜 만들기·목록·지우기', async () => {
    const db = app('u1');
    await assertSucceeds(setDoc(doc(db, 'users/u1/saves/ev1'), save()));
    await assertSucceeds(getDocs(collection(db, 'users/u1/saves')));
    await assertSucceeds(deleteDoc(doc(db, 'users/u1/saves/ev1')));
  });

  test('남의 찜은 읽기·쓰기 불가', async () => {
    await seed((db) => setDoc(doc(db, 'users/u2/saves/ev1'), save()));
    await assertFails(getDocs(collection(app('u1'), 'users/u2/saves')));
    await assertFails(setDoc(doc(app('u1'), 'users/u2/saves/ev2'), save('ev2')));
    await assertFails(deleteDoc(doc(app('u1'), 'users/u2/saves/ev1')));
  });

  test('문서 ID와 eventId가 다르거나, 정해진 칸 밖이면 거부', async () => {
    await assertFails(setDoc(doc(app(), 'users/u1/saves/ev1'), save('other')));
    await assertFails(setDoc(doc(app(), 'users/u1/saves/ev1'), { ...save(), hack: true }));
    // 언어별 제목 (찜 알림 제목, 다국어 3단계)
    await assertSucceeds(setDoc(doc(app(), 'users/u1/saves/ev1'), { ...save(), i18n: { en: 'Chiikawa Pop-up' } }));
  });

  test('API-010 비교 결과 쓰기 (기간 변경·내려감·다시 공개)', async () => {
    const ref = doc(app(), 'users/u1/saves/ev1');
    await assertSucceeds(setDoc(ref, save()));
    await assertSucceeds(
      updateDoc(ref, {
        startDate: '2026-12-01',
        endDate: '2026-12-15',
        changed: 'period',
        syncedAt: Timestamp.now(),
      }),
    );
    await assertSucceeds(updateDoc(ref, { changed: 'removed', syncedAt: Timestamp.now() }));
    await assertSucceeds(updateDoc(ref, { changed: deleteField(), syncedAt: Timestamp.now() }));
  });

  test('로그인 전에는 불가', () =>
    assertFails(setDoc(doc(guest(), 'users/u1/saves/ev1'), save())));
});

describe('reports: 정보 오류 신고 (SCR-015)', () => {
  /** FirestoreReportGateway가 쓰는 모양 */
  const report = (extra = {}) => ({
    eventId: 'ev1',
    uid: 'u1',
    reason: 'ended',
    day: '20261216',
    status: 'open',
    createdAt: serverTimestamp(),
    ...extra,
  });

  test('신고 만들기', () =>
    assertSucceeds(setDoc(doc(app(), 'reports/ev1_u1_20261216'), report())));

  test('같은 날 두 번째 신고는 거부 (덮어쓰기 = 수정)', async () => {
    await assertSucceeds(setDoc(doc(app(), 'reports/ev1_u1_20261216'), report()));
    await assertFails(
      setDoc(doc(app(), 'reports/ev1_u1_20261216'), report({ reason: 'place' })),
    );
  });

  test('다음 날에는 다시 신고 가능', async () => {
    await assertSucceeds(setDoc(doc(app(), 'reports/ev1_u1_20261216'), report()));
    await assertSucceeds(
      setDoc(doc(app(), 'reports/ev1_u1_20261217'), report({ day: '20261217' })),
    );
  });

  test('기타 메모는 100자까지', async () => {
    await assertSucceeds(
      setDoc(
        doc(app(), 'reports/ev2_u1_20261216'),
        report({ eventId: 'ev2', reason: 'other', memo: '가'.repeat(100) }),
      ),
    );
    await assertFails(
      setDoc(
        doc(app(), 'reports/ev3_u1_20261216'),
        report({ eventId: 'ev3', reason: 'other', memo: '가'.repeat(101) }),
      ),
    );
  });

  test('남의 이름으로, 문서 ID가 규칙과 다르게, 모르는 사유로는 거부', async () => {
    await assertFails(
      setDoc(doc(app('u1'), 'reports/ev1_u2_20261216'), report({ uid: 'u2' })),
    );
    await assertFails(setDoc(doc(app(), 'reports/anything'), report()));
    await assertFails(
      setDoc(doc(app(), 'reports/ev1_u1_20261216'), report({ reason: 'spam' })),
    );
  });

  test('관리자 웹 신고 처리 (ADM-04): 미처리·처리됨 목록, 묶음 처리', async () => {
    await seed(async (db) => {
      await setDoc(doc(db, 'reports/ev1_u1_20261216'), report());
      await setDoc(doc(db, 'reports/ev1_u2_20261216'), report({ uid: 'u2', reason: 'place' }));
    });
    const fs = admin();
    // admin/src/lib/reports.ts와 같은 조회
    const open = await assertSucceeds(
      getDocs(
        query(collection(fs, 'reports'), where('status', '==', 'open'), orderBy('createdAt', 'asc'), limit(200)),
      ),
    );
    if (open.size !== 2) throw new Error(`미처리 ${open.size}건`);
    const batch = writeBatch(fs);
    for (const d of open.docs) batch.update(d.ref, { status: 'resolved', resolvedAt: serverTimestamp() });
    await assertSucceeds(batch.commit());
    const closed = await assertSucceeds(
      getDocs(
        query(
          collection(fs, 'reports'),
          where('status', 'in', ['resolved', 'rejected']),
          orderBy('resolvedAt', 'desc'),
          limit(50),
        ),
      ),
    );
    if (closed.size !== 2) throw new Error(`처리됨 ${closed.size}건`);
    // 앱 사용자는 목록을 볼 수 없음
    await assertFails(getDocs(query(collection(app(), 'reports'), where('status', '==', 'open'))));
  });

  test('신고 읽기·처리는 관리자만, 지우기는 아무도', async () => {
    await seed((db) => setDoc(doc(db, 'reports/ev1_u1_20261216'), report()));
    await assertFails(getDoc(doc(app(), 'reports/ev1_u1_20261216')));
    await assertSucceeds(getDoc(doc(admin(), 'reports/ev1_u1_20261216')));
    await assertSucceeds(
      updateDoc(doc(admin(), 'reports/ev1_u1_20261216'), { status: 'resolved' }),
    );
    await assertFails(deleteDoc(doc(admin(), 'reports/ev1_u1_20261216')));
  });
});

describe('feedback: 피드백 보내기 (설정)', () => {
  // lib/features/feedback/feedback_gateway.dart가 보내는 모양
  const feedback = (extra = {}) => ({
    uid: 'u1',
    text: '지도 길찾기가 바로 열렸으면 좋겠어요',
    platform: 'iOS',
    appVersion: '1.0.0',
    createdAt: serverTimestamp(),
    ...extra,
  });
  const add = (data, uid = 'u1') => setDoc(doc(collection(app(uid), 'feedback')), data);

  test('로그인한 사용자는 피드백 만들기 (앱 버전은 없어도 됨)', async () => {
    await assertSucceeds(add(feedback()));
    const { appVersion: _, ...noVersion } = feedback();
    await assertSucceeds(add(noVersion));
  });

  test('잘못된 피드백은 거부 (로그인 전·남의 이름·빈 글·1000자 초과·다른 칸·시각)', async () => {
    await assertFails(setDoc(doc(collection(guest(), 'feedback')), feedback()));
    await assertFails(add(feedback({ uid: 'u2' })));
    await assertFails(add(feedback({ text: '' })));
    await assertFails(add(feedback({ text: '가'.repeat(1001) })));
    await assertSucceeds(add(feedback({ text: '가'.repeat(1000) })));
    await assertFails(add(feedback({ email: 'a@b.c' })));
    await assertFails(add(feedback({ createdAt: Timestamp.fromDate(new Date('2020-01-01')) })));
  });

  test('앱은 읽기·고치기·지우기 불가, 관리자는 최신순 목록 + 읽음 표시만 (ADM-06)', async () => {
    await seed((db) => setDoc(doc(db, 'feedback/f1'), { ...feedback(), createdAt: Timestamp.now() }));
    await assertFails(getDoc(doc(app('u1'), 'feedback/f1')));
    await assertFails(updateDoc(doc(app('u1'), 'feedback/f1'), { text: '수정' }));
    await assertFails(updateDoc(doc(app('u1'), 'feedback/f1'), { readAt: serverTimestamp() }));
    await assertFails(deleteDoc(doc(app('u1'), 'feedback/f1')));
    await assertSucceeds(getDocs(query(collection(admin(), 'feedback'), orderBy('createdAt', 'desc'), limit(200))));
    await assertSucceeds(updateDoc(doc(admin(), 'feedback/f1'), { readAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(doc(admin(), 'feedback/f1'), { readAt: deleteField() }));
    await assertFails(updateDoc(doc(admin(), 'feedback/f1'), { text: '관리자가 수정' }));
    await assertFails(deleteDoc(doc(admin(), 'feedback/f1')));
  });
});

describe('submissions: 행사 제보 (SCR-016)', () => {
  const submission = (extra = {}) => ({
    uid: 'u1',
    title: '성수 새 팝업',
    url: 'https://instagram.com/p/abc',
    region: 'seongsu',
    status: 'pending',
    createdAt: serverTimestamp(),
    ...extra,
  });

  test('제보 만들기, 내 제보만 읽기', async () => {
    const ref = doc(collection(app('u1'), 'submissions'));
    await assertSucceeds(setDoc(ref, submission()));
    await assertSucceeds(getDoc(ref));
    await assertFails(getDoc(doc(app('u2'), 'submissions', ref.id)));
  });

  test('잘못된 제보는 거부 (남의 이름·링크 형식·제목 길이·상태)', async () => {
    const add = (data) => setDoc(doc(collection(app('u1'), 'submissions')), data);
    await assertFails(add(submission({ uid: 'u2' })));
    await assertFails(add(submission({ url: 'instagram.com/p/abc' })));
    await assertFails(add(submission({ title: '가'.repeat(51) })));
    await assertFails(add(submission({ status: 'approved' })));
    await assertFails(add(submission({ title: '' })));
    await assertFails(add(submission({ eventId: 'ev1' })));
    await assertFails(add(submission({ createdAt: Timestamp.fromDate(new Date('2020-01-01')) })));
  });

  test('관리자는 대기 제보를 오래된 순으로 읽음 (ADM-05)', async () => {
    await seed((db) => setDoc(doc(db, 'submissions/s1'), { ...submission(), createdAt: Timestamp.now() }));
    await assertSucceeds(
      getDocs(
        query(
          collection(admin(), 'submissions'),
          where('status', '==', 'pending'),
          orderBy('createdAt', 'asc'),
          limit(200),
        ),
      ),
    );
    // 앱 사용자는 남의 것이 섞일 수 있는 목록 조회 불가
    await assertFails(getDocs(query(collection(app('u1'), 'submissions'), where('status', '==', 'pending'))));
  });

  test('푸시 주소 저장 (PUSH-01): 내 users 문서에 fcmFid', async () => {
    await assertSucceeds(
      setDoc(doc(app('u1'), 'users/u1'), { fcmFid: 'fid', fcmFidAt: serverTimestamp() }, { merge: true }),
    );
    await assertFails(setDoc(doc(app('u1'), 'users/u2'), { fcmFid: 'fid' }, { merge: true }));
  });

  test('앱은 제보를 고치거나 지울 수 없음', async () => {
    await seed((db) => setDoc(doc(db, 'submissions/s1'), submission()));
    await assertFails(updateDoc(doc(app('u1'), 'submissions/s1'), { title: '수정' }));
    await assertFails(deleteDoc(doc(app('u1'), 'submissions/s1')));
  });
});

describe('premiumInterests: 프리미엄 신청 (내 UID 문서 1개)', () => {
  test('내 문서만 만들기, 덮어쓰기 불가', async () => {
    await assertSucceeds(
      setDoc(doc(app('u1'), 'premiumInterests/u1'), { createdAt: serverTimestamp() }),
    );
    await assertFails(
      setDoc(doc(app('u1'), 'premiumInterests/u1'), { createdAt: serverTimestamp() }),
    );
    await assertFails(
      setDoc(doc(app('u1'), 'premiumInterests/u2'), { createdAt: serverTimestamp() }),
    );
  });
});

describe('popupGroups · popupCandidates: 팝업 후보 묶음 (ADM-03)', () => {
  beforeEach(() =>
    seed(async (db) => {
      await setDoc(doc(db, 'popupGroups/g1'), {
        region: 'seongsu', title: '오픈AI, 성수동에 챗GPT 팝업', tokens: ['챗gpt'], count: 2, newsCount: 1,
        firstPostedAt: '2026-12-07', lastPostedAt: '2026-12-13',
        votes: { start: {}, end: { '2026-12-20': 2 }, address: {}, hours: {} }, status: 'new',
      });
      await setDoc(doc(db, 'popupGroups/g2'), {
        region: 'seongsu', title: '처리한 묶음', tokens: [], count: 1, newsCount: 0,
        firstPostedAt: '2026-12-01', lastPostedAt: '2026-12-01', votes: {}, status: 'rejected',
      });
      for (const id of ['c1', 'c2']) {
        await setDoc(doc(db, `popupCandidates/${id}`), {
          keyword: '성수 팝업', region: 'seongsu', title: id, url: `https://a/${id}`, channel: 'naver_blog',
          postedAt: '2026-12-13', status: 'new', groupId: 'g1', facts: { end: '2026-12-20' },
        });
      }
    }),
  );

  test('관리자: 처리할 묶음 최근 글 순 목록, 묶음 안의 글', async () => {
    const groups = await assertSucceeds(
      getDocs(query(collection(admin(), 'popupGroups'), where('status', '==', 'new'), orderBy('lastPostedAt', 'desc'), limit(1000))),
    );
    assert.deepEqual(groups.docs.map((d) => d.id), ['g1']);
    const posts = await assertSucceeds(getDocs(query(collection(admin(), 'popupCandidates'), where('groupId', '==', 'g1'))));
    assert.equal(posts.size, 2);
  });

  test('관리자: 묶음과 글을 한 번에 등록함 + 행사 ID (decideGroups)', async () => {
    const db = admin();
    const batch = writeBatch(db);
    const change = { status: 'registered', reviewedAt: serverTimestamp(), eventId: 'e1' };
    for (const path of ['popupGroups/g1', 'popupCandidates/c1', 'popupCandidates/c2']) batch.update(doc(db, path), change);
    await assertSucceeds(batch.commit());
    await assertSucceeds(updateDoc(doc(admin(), 'popupGroups/g1'), { status: 'rejected', reviewedAt: serverTimestamp() }));
  });

  test('관리자: 처리 전 묶음의 분류만 고침 (genre + genreManual)', async () => {
    await assertFails(updateDoc(doc(admin(), 'popupGroups/g1'), { genre: 'fnb' })); // 손으로 고쳤다는 표시 없이는 안 됨
    await assertSucceeds(updateDoc(doc(admin(), 'popupGroups/g1'), { genre: 'fnb', genreManual: true }));
    await assertFails(updateDoc(doc(admin(), 'popupGroups/g1'), { genre: 'food', genreManual: true }));
    await assertFails(updateDoc(doc(admin(), 'popupGroups/g1'), { genre: 'fnb', genreManual: true, title: '고친 제목' }));
    await assertFails(updateDoc(doc(app(), 'popupGroups/g1'), { genre: 'fnb', genreManual: true }));
    await assertSucceeds(updateDoc(doc(admin(), 'popupGroups/g1'), { status: 'rejected', reviewedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(admin(), 'popupGroups/g1'), { genre: 'tech', genreManual: true }));
  });

  test('관리자: 목록에서 삭제 = 상태 deleted (문서는 남김)', async () => {
    const db = admin();
    const batch = writeBatch(db);
    const change = { status: 'deleted', reviewedAt: serverTimestamp() };
    for (const path of ['popupGroups/g1', 'popupCandidates/c1', 'popupCandidates/c2']) batch.update(doc(db, path), change);
    await assertSucceeds(batch.commit());
  });

  test('관리자도 상태·검토 시각·행사 ID 밖의 칸, 정해진 상태 밖의 값은 못 바꿈', async () => {
    await assertFails(updateDoc(doc(admin(), 'popupGroups/g1'), { title: '고친 제목' }));
    await assertFails(updateDoc(doc(admin(), 'popupGroups/g1'), { status: 'new' }));
    await assertFails(updateDoc(doc(admin(), 'popupGroups/g1'), { status: 'expired' }));
    await assertFails(updateDoc(doc(admin(), 'popupCandidates/c1'), { groupId: 'g2' }));
    await assertFails(updateDoc(doc(admin(), 'popupCandidates/c1'), { status: 'new' }));
  });

  test('만들기·지우기는 아무도 (FN-02만), 앱은 읽기도 불가', async () => {
    await assertFails(setDoc(doc(admin(), 'popupGroups/g9'), { status: 'new' }));
    await assertFails(deleteDoc(doc(admin(), 'popupGroups/g1')));
    await assertFails(setDoc(doc(admin(), 'popupCandidates/c9'), { status: 'new' }));
    await assertFails(deleteDoc(doc(admin(), 'popupCandidates/c1')));
    await assertFails(getDoc(doc(app(), 'popupGroups/g1')));
    await assertFails(getDoc(doc(app(), 'popupCandidates/c1')));
    await assertFails(updateDoc(doc(app(), 'popupGroups/g1'), { status: 'rejected' }));
  });
});

describe('fairCandidates: 박람회 후보 (ADM-11)', () => {
  beforeEach(() =>
    seed(async (db) => {
      await setDoc(doc(db, 'fairCandidates/coex_a1'), {
        venue: 'coex', sourceId: 'a1', url: 'https://www.coex.co.kr/exhibitions/a1/', title: '서울일러스트레이션페어',
        startDate: '2026-12-24', endDate: '2026-12-27', hall: 'Hall C', kind: 'Exhibition',
        detail: { hours: '10:00 - 18:00' }, audience: 'consumer', hints: ['+일러스트', '+페어'], status: 'new',
      });
      await setDoc(doc(db, 'fairCandidates/setec_2'), {
        venue: 'setec', sourceId: '2', url: 'https://www.setec.or.kr/front/schedule/view.do?sIdx=2', title: '처리한 후보',
        startDate: '2026-12-26', endDate: '2026-12-29', audience: 'unsure', hints: [], status: 'rejected',
      });
    }),
  );

  test('관리자: 처리할 후보 목록 (status 하나로, 색인 없이)', async () => {
    const list = await assertSucceeds(getDocs(query(collection(admin(), 'fairCandidates'), where('status', '==', 'new'))));
    assert.deepEqual(list.docs.map((d) => d.id), ['coex_a1']);
    await assertSucceeds(getDoc(doc(admin(), 'fairCandidates/setec_2')));
  });

  test('관리자: 등록함 + 행사 ID, 이미 있음, 박람회 아님 (decideFair)', async () => {
    await assertSucceeds(
      updateDoc(doc(admin(), 'fairCandidates/coex_a1'), { status: 'registered', reviewedAt: serverTimestamp(), eventId: 'e1' }),
    );
    await assertSucceeds(updateDoc(doc(admin(), 'fairCandidates/coex_a1'), { status: 'duplicate', reviewedAt: serverTimestamp() }));
    const db = admin();
    const batch = writeBatch(db);
    batch.update(doc(db, 'fairCandidates/coex_a1'), { status: 'rejected', reviewedAt: serverTimestamp() });
    await assertSucceeds(batch.commit());
    await assertSucceeds(updateDoc(doc(admin(), 'fairCandidates/coex_a1'), { status: 'deleted', reviewedAt: serverTimestamp() }));
  });

  test('관리자: 처리 전 후보의 분류만 고침 (audience + audienceManual)', async () => {
    await assertFails(updateDoc(doc(admin(), 'fairCandidates/coex_a1'), { audience: 'b2b' })); // 손으로 고쳤다는 표시 없이는 안 됨
    await assertSucceeds(updateDoc(doc(admin(), 'fairCandidates/coex_a1'), { audience: 'seminar', audienceManual: true }));
    await assertFails(updateDoc(doc(admin(), 'fairCandidates/coex_a1'), { audience: 'consumer', audienceManual: true }));
    await assertFails(updateDoc(doc(admin(), 'fairCandidates/setec_2'), { audience: 'b2b', audienceManual: true })); // 처리한 후보
    await assertFails(updateDoc(doc(app(), 'fairCandidates/coex_a1'), { audience: 'b2b', audienceManual: true }));
  });

  test('관리자: 끝나지 않은 처리할 후보만 (status + endDate 색인)', async () => {
    const list = await assertSucceeds(
      getDocs(query(collection(admin(), 'fairCandidates'), where('status', '==', 'new'), where('endDate', '>=', '2026-12-28'))),
    );
    assert.deepEqual(list.docs.map((d) => d.id), []);
  });

  test('관리자도 상태·검토 시각·행사 ID 밖의 칸, 정해진 상태 밖의 값은 못 바꿈', async () => {
    await assertFails(updateDoc(doc(admin(), 'fairCandidates/coex_a1'), { title: '고친 제목' }));
    await assertFails(updateDoc(doc(admin(), 'fairCandidates/coex_a1'), { status: 'new' }));
    await assertFails(updateDoc(doc(admin(), 'fairCandidates/coex_a1'), { status: 'expired' }));
    await assertFails(updateDoc(doc(admin(), 'fairCandidates/coex_a1'), { status: 'rejected', audience: 'trade' }));
  });

  test('만들기·지우기는 아무도 (FN-05만), 앱은 읽기도 불가', async () => {
    await assertFails(setDoc(doc(admin(), 'fairCandidates/coex_new'), { status: 'new' }));
    await assertFails(deleteDoc(doc(admin(), 'fairCandidates/coex_a1')));
    await assertFails(getDoc(doc(app(), 'fairCandidates/coex_a1')));
    await assertFails(getDocs(query(collection(app(), 'fairCandidates'), where('status', '==', 'new'))));
    await assertFails(updateDoc(doc(app(), 'fairCandidates/coex_a1'), { status: 'rejected' }));
    await assertFails(getDoc(doc(guest(), 'fairCandidates/coex_a1')));
  });
});
