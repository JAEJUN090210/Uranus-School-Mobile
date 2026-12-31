import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared/shared.dart';

void main() {
  late MemoryStore store;
  late FakePush source;
  late List<(String, PushWanted)> sent;
  late bool online;

  setUp(() {
    store = MemoryStore();
    source = FakePush();
    sent = [];
    online = true;
  });

  Future<void> send(String address, PushWanted wanted) async {
    if (!online) throw const Disconnection();
    sent.add((address, wanted));
  }

  Future<Push> open(WidgetTester tester, {bool connect = true}) async {
    final push = Push(store, source);
    if (connect) push.connect(send);
    await push.start();
    await tester.pump();
    return push;
  }

  Future<void> comeBack(WidgetTester tester) async {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
  }

  const all = (timetable: true, notice: true);

  testWidgets('받을 사람이 정해지면 한 번만 묻고, 앱을 켤 때마다 등록한다', (tester) async {
    final empty = await open(tester, connect: false);
    expect((source.asked, source.registeredNow), (0, false));
    empty.connect(send);
    await tester.pump();
    expect(sent, [('device-1', all)]);
    empty.dispose();

    final again = await open(tester);
    expect(source.asked, 1);
    expect(sent, hasLength(2));
    await comeBack(tester);
    expect(sent, hasLength(2), reason: '방금 등록했으면 다시 하지 않는다');
    again.dispose();
  });

  testWidgets('허용하지 않으면 등록하지 않고, 켜려고 하면 이유를 알 수 있다', (tester) async {
    source.answer = false;
    final push = await open(tester);
    expect(push.wanted, (timetable: false, notice: false));
    expect(sent, isEmpty);
    expect((source.registeredNow, push.blocked), (false, false));
    await push.change((timetable: false, notice: true));
    expect((source.asked, push.blocked), (2, true));
    // 휴대폰의 설정에서 허용하고 돌아온다.
    source.permitted = true;
    await comeBack(tester);
    expect(push.blocked, isFalse);
    expect(sent.single.$2, (timetable: false, notice: true));
    push.dispose();
  });

  testWidgets('모두 끄면 서버와 휴대폰에서 등록을 지운다', (tester) async {
    final push = await open(tester);
    await push.change((timetable: false, notice: false));
    expect(sent.last.$2, (timetable: false, notice: false));
    expect(source.registeredNow, isFalse);
    await push.change((timetable: true, notice: false));
    await tester.pump();
    expect(source.registeredNow, isTrue);
    expect(sent.last.$2, (timetable: true, notice: false));
    push.dispose();
  });

  testWidgets('연결이 끊겨 하지 못한 일은 나중에 한다', (tester) async {
    online = false;
    final push = await open(tester);
    expect(sent, isEmpty);
    online = true;
    await comeBack(tester);
    expect(sent, hasLength(1));

    source.online = false;
    await push.disconnect();
    expect(source.registeredNow, isTrue);
    push.dispose();
    source.online = true;
    final next = await open(tester, connect: false);
    expect(source.registeredNow, isFalse);
    next.dispose();
  });

  testWidgets('쓸 수 없는 휴대폰에서는 묻지도 등록하지도 않는다', (tester) async {
    source.usable = false;
    final push = await open(tester);
    expect((push.available, source.asked, sent.length), (false, 0, 0));
    push.dispose();
  });

  testWidgets('누른 알림은 한 번만 연다', (tester) async {
    source.first = PushMessage.fromData('제목', const {
      'open': 'NOTICE',
      'noticeId': 'n1',
    });
    final push = await open(tester);
    expect(push.take()?.noticeId, 'n1');
    expect(push.take(), isNull);
    expect(PushMessage.fromData('', const {}).place, PushPlace.week);
    push.dispose();
  });
}
