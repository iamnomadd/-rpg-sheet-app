// 2.8.0 — formulários com teclado (wrapper reutilizável).
//
// - Rolar o formulário não tira o foco do campo (o conteúdo fica num
//   [TextFieldTapRegion]); tocar fora da janela continua fechando o teclado.
// - 10 px no topo do conteúdo rolável, para o rótulo flutuante do primeiro
//   campo não ser cortado. Nos diálogos, o mesmo valor sai do contentPadding
//   ([kKeyboardFormDialogPadding]): sem teclado, o campo fica no mesmo lugar.
// - Com o teclado aberto, a janela usa só o espaço acima dele (o Dialog já
//   soma o viewInsets), o título e os botões ficam fixos e só os campos rolam;
//   o campo com foco é rolado até aparecer.
import 'package:flutter/material.dart';

/// Folga no topo do conteúdo rolável do formulário.
const double kKeyboardFormTopPadding = 10;

/// contentPadding do AlertDialog com [KeyboardFormContent]: o padrão do
/// Material 3 com título (24, 16, 24, 24) menos a folga de cima, que passa
/// para dentro da rolagem (o primeiro campo fica no mesmo lugar).
const EdgeInsets kKeyboardFormDialogPadding = EdgeInsets.fromLTRB(24, 16 - kKeyboardFormTopPadding, 24, 24);

/// Conteúdo rolável de um formulário em janela (ver o topo do arquivo).
class KeyboardFormContent extends StatefulWidget {
  final Widget child;
  final ScrollController? controller;

  const KeyboardFormContent({super.key, required this.child, this.controller});

  @override
  State<KeyboardFormContent> createState() => _KeyboardFormContentState();
}

class _KeyboardFormContentState extends State<KeyboardFormContent> {
  /// A área dos campos mudou de tamanho (ex.: o teclado abriu e a janela
  /// encolheu, inclusive durante a animação dela): o campo com foco, se for
  /// deste formulário, é rolado até aparecer inteiro.
  bool _onResize(SizeChangedLayoutNotification _) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final focused = FocusManager.instance.primaryFocus?.context;
      if (focused == null || !focused.mounted) return;
      Element? field;
      var inside = false;
      focused.visitAncestorElements((element) {
        if (field == null && (element.widget is TextField || element.widget is TextFormField)) field = element;
        if (element == context) {
          inside = true;
          return false;
        }
        return true;
      });
      if (!inside) return;
      final target = field ?? focused;
      Scrollable.ensureVisible(target, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
      Scrollable.ensureVisible(target, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart);
    });
    return false;
  }

  @override
  Widget build(BuildContext context) => NotificationListener<SizeChangedLayoutNotification>(
        onNotification: _onResize,
        child: SizeChangedLayoutNotifier(
          child: TextFieldTapRegion(
            child: SingleChildScrollView(
              key: const ValueKey('keyboard-form-scroll'),
              controller: widget.controller,
              padding: const EdgeInsets.only(top: kKeyboardFormTopPadding),
              child: widget.child,
            ),
          ),
        ),
      );
}

/// Há teclado aberto (o sistema reservou espaço embaixo da tela)?
bool keyboardOpen(BuildContext context) => MediaQuery.viewInsetsOf(context).bottom > 0;
