import assert from "node:assert/strict";
import { test } from "node:test";
import { cleanTitle, popupDraft } from "../../shared/popup-draft";
import { isPrivateAddress, pageImageCandidates } from "../src/lib/images";

test("popupDraft: 따옴표 안 이름과 기사 머리 회사명", () => {
  assert.deepEqual(popupDraft({ title: "SAMG엔터, 용산 아이파크몰서 ‘메탈카드봇’ 첫 팝업스토어" }), {
    title: "SAMG엔터 메탈카드봇",
    brand: "SAMG엔터",
    imageQuery: "SAMG엔터 로고",
  });
  assert.equal(popupDraft({ title: "[현장] 홍대에 뜬 '실버니아'! 출시 D-2 '실버 팰리스' 팝업 열기 '후끈..." }).title, "실버 팰리스");
  // 슬로건 따옴표는 이름이 아님, 그 뒤 회사명은 브랜드
  const d = popupDraft({ title: "'프리미엄만 모았다' 데상트, 신세계 강남서 팝업 전개" });
  assert.equal(d.title, "데상트");
  assert.equal(d.brand, "데상트");
});

test("popupDraft: 팝업 앞 낱말에서 장소·숫자·흔한 말 빼기", () => {
  assert.equal(popupDraft({ title: "성수 베리시 헬로키티 팝업스토어 | 운영시간 · 위치" }).title, "베리시 헬로키티");
  assert.equal(popupDraft({ title: "어그 성수 팝업 12월 30일까지, 겨울 신발" }).title, "어그");
  assert.equal(popupDraft({ title: "[트렌드 LAB] 성수 999휴머니티 × 기묘한 이야기 팝업 방문 후기" }).title, "999휴머니티 × 기묘한 이야기");
  assert.equal(popupDraft({ title: "성수 팝업스토어 할리데이비슨 오늘 12월 14일 마지막" }).title, "할리데이비슨");
  // 이름을 못 찾으면 묶음 핵심 낱말
  assert.equal(popupDraft({ title: "서울 인사동 크리스마스 팝업 가스파드와 리사", tokens: ["헬로카봇"] }).title, "헬로카봇");
  assert.equal(popupDraft({ title: "벨벳바니 성수 팝업스토어, VETTY’S CHRISTMAS" }).imageQuery, "벨벳바니 로고");
});

test("popupDraft: 이름을 넉넉하게 (팝업스토어 안 붙임, 회사명 앞에, 흔한 말도 이름 안이면 포함)", () => {
  assert.equal(popupDraft({ title: "오브제바이쿤달, 성수서 'Holiday Wishes' 팝업스토어 개최...연말 선물" }).title, "오브제바이쿤달 Holiday Wishes");
  assert.equal(popupDraft({ title: "세븐일레븐, 성수동서 하정우 와인 팝업 … 크리스마스 수요 공략" }).title, "세븐일레븐 하정우 와인");
  assert.equal(popupDraft({ title: "몬치치 해피 윈터 팝업스토어 오픈, 성수 팝업 일정부터" }).title, "몬치치 해피 윈터");
  assert.equal(popupDraft({ title: "알랭 뒤카스 쇼콜라 파리 팝업 더현대 롯데월드몰" }).title, "알랭 뒤카스 쇼콜라 파리");
  assert.equal(popupDraft({ title: "[렌즈미 팝업] 2026 LENSME AWARDS 성수 연말 팝업 (12.18 ~ 12.30)" }).title, "LENSME AWARDS");
  // 따옴표 이름 끝의 "팝업스토어"는 뗌
  assert.equal(popupDraft({ title: "용산서 '산리오 팝업스토어' 열려" }).title, "산리오");
});

test("cleanTitle: 머리표·꼬리 자르기", () => {
  assert.equal(cleanTitle("[Biz & Now] 빈폴, 북촌에 팝업 오픈"), "빈폴, 북촌에 팝업 오픈");
  assert.equal(cleanTitle("스파이 패밀리 팝업스토어 12월 16일 오픈｜합정·부산 ...."), "스파이 패밀리 팝업스토어 12월 16일 오픈");
});

test("pageImageCandidates: og:image → twitter → 아이콘, 상대 주소는 절대 주소로", () => {
  const html = `<html><head>
    <link rel="icon" href="/favicon.png">
    <meta property="og:image" content="https://cdn.example.com/a.jpg?x=1&amp;y=2">
    <meta name="twitter:image" content="//cdn.example.com/b.jpg">
    <link rel="apple-touch-icon" href="touch.png">
    <meta property="og:image" content="https://cdn.example.com/a.jpg?x=1&amp;y=2">
  </head></html>`;
  assert.deepEqual(pageImageCandidates(html, "https://brand.example.com/popup/"), [
    "https://cdn.example.com/a.jpg?x=1&y=2",
    "https://cdn.example.com/b.jpg",
    "https://brand.example.com/popup/touch.png",
    "https://brand.example.com/favicon.png",
  ]);
  assert.deepEqual(pageImageCandidates("<p>no head</p>", "https://x.com"), []);
});

test("isPrivateAddress: 내부 주소는 열지 않음", () => {
  for (const ip of ["127.0.0.1", "10.1.2.3", "172.16.0.1", "192.168.0.10", "169.254.169.254", "100.64.0.1", "0.0.0.0", "::1", "fd00::1", "fe80::1", "::ffff:10.0.0.1"]) {
    assert.equal(isPrivateAddress(ip), true, ip);
  }
  for (const ip of ["8.8.8.8", "142.250.196.110", "172.32.0.1", "2404:6800:4004::200e"]) {
    assert.equal(isPrivateAddress(ip), false, ip);
  }
});
