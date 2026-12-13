import assert from "node:assert/strict";
import { test } from "node:test";
import { resolveSubmissionSchema } from "../../shared/event-schema";
import { registeredMessage, subjectParticle } from "../src/lib/korean";

test("subjectParticle: 받침 있으면 이, 없으면 가, 한글이 아니면 이(가)", () => {
  assert.equal(subjectParticle("성수 팝업"), "이");
  assert.equal(subjectParticle("블루보틀 카페"), "가");
  assert.equal(subjectParticle("POP UP"), "이(가)");
  assert.equal(subjectParticle(""), "이(가)");
});

test("registeredMessage: 카피 덱 문구", () => {
  assert.equal(registeredMessage("블루보틀 팝업"), "제보하신 블루보틀 팝업이 등록됐어요");
});

test("resolveSubmissionSchema: 등록됨은 행사 ID 필요, 반려는 필요 없음", () => {
  assert.equal(resolveSubmissionSchema.safeParse({ submissionId: "s1", status: "registered" }).success, false);
  assert.equal(
    resolveSubmissionSchema.safeParse({ submissionId: "s1", status: "registered", eventId: " " }).success,
    false,
  );
  assert.equal(
    resolveSubmissionSchema.safeParse({ submissionId: "s1", status: "registered", eventId: "ev1" }).success,
    true,
  );
  assert.equal(resolveSubmissionSchema.safeParse({ submissionId: "s1", status: "rejected" }).success, true);
  assert.equal(resolveSubmissionSchema.safeParse({ submissionId: "s1", status: "pending" }).success, false);
});
