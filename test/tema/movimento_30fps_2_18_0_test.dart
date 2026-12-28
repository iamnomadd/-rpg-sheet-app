// 2.18.0 — movimento contínuo do personagem parado a ~30 quadros por
// segundo (LowRateTicker). Fica na 2.18.1, que retirou a fluidez nativa
// (antes em fluidez_2_18_0_test.dart).
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_sheet_app/widgets/low_rate_ticker.dart';

void main() {
  group('movimento contínuo a ~30 quadros por segundo', () {
    testWidgets('o controlador pede no máximo ~30 quadros por segundo e o valor segue o tempo', (tester) async {
      late AnimationController controller;
      await tester.pumpWidget(_Host(onController: (c) => controller = c));
      var ticks = 0;
      controller.addListener(() => ticks++);
      // 1 s em quadros de 8 ms (120 Hz).
      for (var i = 0; i < 125; i++) {
        await tester.pump(const Duration(milliseconds: 8));
      }
      expect(ticks, inInclusiveRange(25, 34));
      // O valor vem do tempo do quadro: a duração (2 s) não muda.
      expect(controller.value, closeTo(0.5, 0.03));
      controller.stop();
    });

    testWidgets('fora da tela (TickerMode desligado), o ticker fica parado', (tester) async {
      late AnimationController controller;
      await tester.pumpWidget(TickerMode(enabled: false, child: _Host(onController: (c) => controller = c)));
      var ticks = 0;
      controller.addListener(() => ticks++);
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(ticks, 0);
      expect(SchedulerBinding.instance.transientCallbackCount, 0);
    });
  });
}

class _Host extends StatefulWidget {
  final void Function(AnimationController) onController;
  const _Host({required this.onController});
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> with LowRateTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 2));
  @override
  void initState() {
    super.initState();
    widget.onController(_c);
    _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}
