import test from "node:test";
import assert from "node:assert/strict";
import {
  extractMessageReactors,
  markMentionRepliesFromReactions,
} from "./mentions.mjs";

test("extractMessageReactors reads LIKE/LOVE/FUN reactions and ignores UNDO & botMid", () => {
  const msg = {
    raw: {
      id: "1001",
      createdTime: 1700000000000,
      reactions: [
        { fromUserMid: "u_an", atMillis: 1700000010000, reactionType: { predefinedReactionType: 2 } }, // NICE (Like)
        { fromUserMid: "u_binh", atMillis: 1700000020000, reactionType: { predefinedReactionType: "LOVE" } }, // Tim
        { fromUserMid: "u_cuong", atMillis: 1700000030000, reactionType: { predefinedReactionType: 1 } }, // UNDO
        { fromUserMid: "u_dung", atMillis: 1700000040000, reactionType: { predefinedReactionType: "UNDO" } },
        { fromUserMid: "u_bot", atMillis: 1700000050000, reactionType: { predefinedReactionType: 3 } },
      ],
    },
  };

  const reactors = extractMessageReactors(msg, "u_bot");
  assert.deepEqual(reactors, [
    { mid: "u_an", atMillis: 1700000010000 },
    { mid: "u_binh", atMillis: 1700000020000 },
  ]);
});

test("markMentionRepliesFromReactions counts like/heart on tagged message or follow-up message", () => {
  const tracked = [
    {
      id: "c_group:2001",
      groupMid: "c_group",
      messageId: "2001",
      targetMids: ["u_an", "u_binh", "u_cuong"],
      repliedMids: [],
      createdAt: 1700000100000,
      notified: false,
    },
  ];

  const messages = [
    // Tin cũ hơn tag và reaction cũng cũ hơn -> không tính
    {
      raw: {
        id: "1999",
        createdTime: 1700000000000,
        reactions: [
          { fromUserMid: "u_cuong", atMillis: 1700000050000, reactionType: { predefinedReactionType: 2 } },
        ],
      },
    },
    // Chính tin nhắn bị tag -> u_an thả Like (NICE = 2), u_cuong bỏ cảm xúc (UNDO = 1)
    {
      raw: {
        id: "2001",
        createdTime: 1700000100000,
        reactions: [
          { fromUserMid: "u_an", atMillis: 1700000120000, reactionType: { predefinedReactionType: 2 } },
          { fromUserMid: "u_cuong", atMillis: 1700000130000, reactionType: { predefinedReactionType: 1 } },
        ],
      },
    },
    // Tin nhắn sau đó trong nhóm -> u_binh thả Tim (LOVE = 3)
    {
      raw: {
        id: "2002",
        createdTime: 1700000150000,
        reactions: [
          { fromUserMid: "u_binh", atMillis: 1700000160000, reactionType: { predefinedReactionType: 3 } },
        ],
      },
    },
  ];

  const dirty = markMentionRepliesFromReactions(tracked, "c_group", messages, "u_bot");
  assert.equal(dirty, true);
  assert.deepEqual(tracked[0].repliedMids, ["u_an", "u_binh"]);
  assert.equal(tracked[0].notified, false);

  // Khi u_cuong thả Haha (4) -> đủ cả 3 người -> tự động đánh dấu notified = true
  messages[1].raw.reactions.push({
    fromUserMid: "u_cuong",
    atMillis: 1700000200000,
    reactionType: { predefinedReactionType: 4 },
  });
  const dirty2 = markMentionRepliesFromReactions(tracked, "c_group", messages, "u_bot");
  assert.equal(dirty2, true);
  assert.deepEqual(tracked[0].repliedMids, ["u_an", "u_binh", "u_cuong"]);
  assert.equal(tracked[0].notified, true);
});
