// 2.0.1 — mantém viva uma página de PageView depois de construída: voltar a
// ela não a reconstrói do zero (nem roda initState de novo). Quando o
// PageView ou a lista de páginas muda, a página que saiu é descartada
// normalmente.
import 'package:flutter/widgets.dart';

class KeepAlivePage extends StatefulWidget {
  final Widget child;

  const KeepAlivePage({super.key, required this.child});

  @override
  State<KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<KeepAlivePage> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
