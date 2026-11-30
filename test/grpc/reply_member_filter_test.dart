import 'dart:io';

import 'package:PiliPlus/grpc/bilibili/main/community/reply/v1.pb.dart';
import 'package:PiliPlus/grpc/reply.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';

ReplyInfo _reply({
  int mid = 1,
  String name = '普通用户',
  String message = 'hello',
  String? v2Name,
}) {
  return ReplyInfo(
    id: Int64(100),
    mid: Int64(mid),
    content: Content(message: message),
    member: Member(mid: Int64(mid), name: name),
    memberV2: v2Name == null
        ? null
        : MemberV2(basic: MemberV2_Basic(name: v2Name)),
  );
}

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('piliplus-reply-filter-');
    Hive.init(tempDir.path);
    GStorage.regAdapter();
    GStorage.setting = await Hive.openBox('setting');
    GStorage.localCache = await Hive.openBox('localCache');
  });

  setUp(() {
    ReplyGrpc.antiGoodsReply = false;
    ReplyGrpc.blockAtOnlyReply = false;
    ReplyGrpc.blockReplyAtCount = null;
    ReplyGrpc.replyRegExp = RegExp('');
    ReplyGrpc.enableFilter = false;
    ReplyGrpc.replyMemberRegExp = RegExp('');
    ReplyGrpc.enableMemberFilter = false;
  });

  tearDownAll(() async {
    await Hive.close();
    await tempDir.delete(recursive: true);
  });

  group('ReplyGrpc username keyword filter', () {
    test('does not filter by username when disabled', () {
      expect(ReplyGrpc.needRemoveGrpc(_reply(name: '推广号')), isFalse);
    });

    test('filters replies whose member.name matches keywords case-insensitively', () {
      ReplyGrpc.replyMemberRegExp = ReplyGrpc.tryCompileRegExp('推广|Official');
      ReplyGrpc.enableMemberFilter = true;

      expect(ReplyGrpc.needRemoveGrpc(_reply(name: '每日推广君')), isTrue);
      expect(ReplyGrpc.needRemoveGrpc(_reply(name: 'game_official')), isTrue);
      expect(ReplyGrpc.needRemoveGrpc(_reply(name: '普通网友')), isFalse);
    });

    test('falls back to memberV2.basic.name when member.name is empty', () {
      ReplyGrpc.replyMemberRegExp = ReplyGrpc.tryCompileRegExp('机器人');
      ReplyGrpc.enableMemberFilter = true;

      expect(
        ReplyGrpc.needRemoveGrpc(_reply(name: '', v2Name: '测试机器人')),
        isTrue,
      );
      expect(
        ReplyGrpc.needRemoveGrpc(_reply(name: '', v2Name: '正常用户')),
        isFalse,
      );
    });

    test('does not match when both member names are empty', () {
      ReplyGrpc.replyMemberRegExp = ReplyGrpc.tryCompileRegExp('foo|');
      ReplyGrpc.enableMemberFilter = true;

      expect(ReplyGrpc.needRemoveGrpc(_reply(name: '')), isFalse);
    });

    test('tryCompileRegExp returns empty RegExp on invalid pattern', () {
      final regExp = ReplyGrpc.tryCompileRegExp('[unclosed');
      expect(regExp.pattern, isEmpty);
    });
  });
}
