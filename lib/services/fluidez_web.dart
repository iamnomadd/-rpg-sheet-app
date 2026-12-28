import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// window.rpgFluidezStatus() do rpg_fluidez.js; null sem o arquivo.
({String state, int fps})? readFluidez() {
  final read = globalContext.getProperty<JSFunction?>('rpgFluidezStatus'.toJS);
  final result = read?.callAsFunction();
  if (result == null || !result.isA<JSObject>()) return null;
  final object = result as JSObject;
  final state = object.getProperty<JSAny?>('state'.toJS);
  final fps = object.getProperty<JSAny?>('fps'.toJS);
  return (
    state: state != null && state.isA<JSString>() ? (state as JSString).toDart : 'default',
    fps: fps != null && fps.isA<JSNumber>() ? (fps as JSNumber).toDartDouble.round() : 0,
  );
}

bool fluidezPendingReport() {
  final pending = globalContext.getProperty<JSFunction?>('rpgFluidezPendingReport'.toJS)?.callAsFunction();
  return pending != null && pending.isA<JSBoolean>() && (pending as JSBoolean).toDart;
}

void fluidezMarkReported() {
  globalContext.getProperty<JSFunction?>('rpgFluidezMarkReported'.toJS)?.callAsFunction();
}
