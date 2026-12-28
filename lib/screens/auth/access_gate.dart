import 'dart:async';

import 'package:flutter/material.dart';
import '../../app/startup_splash.dart';
import '../../services/cloud_service.dart';
import '../../services/password_recovery.dart';
import '../../utils/error_message.dart';
import '../../widgets/install_app_prompt.dart';
import '../../widgets/grimorio_notice.dart';
import '../../widgets/short_buttons.dart';
import '../../widgets/keyboard_form.dart';
import '../../widgets/surge_dialog.dart';

/// Mensagem clara para um erro do "Criar conta" (1.3.72).
String createAccountErrorMessage(Object error) {
  if (error is CloudRequestException) {
    final text = error.message.toLowerCase();
    if (text.contains('already') || text.contains('registered') || text.contains('exists') || text.contains('email_exists')) {
      return 'Este e-mail já está em uso. Use a aba Entrar.';
    }
    if (text.contains('password')) return 'Use uma senha com pelo menos 6 caracteres.';
    if (error.statusCode == 404) return 'A criação de conta ainda não está disponível. Tente novamente mais tarde.';
  }
  return appErrorMessage(error) ?? genericErrorMessage;
}

/// 2.18.0: mensagem da sessão que expirou (a mesma do ensureSession).
const sessionExpiredMessage = 'Sua sessão expirou. Entre novamente.';

class AccessGate extends StatefulWidget {
  final Widget child;
  const AccessGate({super.key,required this.child});
  @override State<AccessGate> createState()=>_AccessGateState();
}
class _AccessGateState extends State<AccessGate>{
  bool _loading=true,_allowed=false,_login=true;
  String? _error;
  /// Aviso informativo (ex.: e-mail de recuperação enviado).
  String? _info;
  /// Sessão do link de recuperação: mostra "Criar nova senha".
  CloudSession? _recovery;
  final _email=TextEditingController(),_password=TextEditingController();
  final _newPassword=TextEditingController(),_confirmPassword=TextEditingController();

  @override void initState(){
    super.initState();
    PasswordRecovery.events.addListener(_onRecovery);
    _check();
    _onRecovery();
  }
  @override void dispose(){
    PasswordRecovery.events.removeListener(_onRecovery);
    _email.dispose();_password.dispose();_newPassword.dispose();_confirmPassword.dispose();
    super.dispose();
  }

  /// Link de recuperação de senha tratado pelo app (1.3.74).
  void _onRecovery(){
    final event=PasswordRecovery.events.value;
    if(event==null||!mounted)return;
    PasswordRecovery.events.value=null;
    final session=event.session;
    if(session!=null){
      setState((){_recovery=session;_error=null;_info=null;_newPassword.clear();_confirmPassword.clear();});
      return;
    }
    if(_allowed&&_recovery==null){
      showGrimorioNotice(context, event.error??passwordRecoveryExpiredMessage, kind: GrimorioNoticeKind.error);
      return;
    }
    setState((){_recovery=null;_login=true;_info=null;_error=event.error;});
  }

  Future<void> _forgotPassword() async{
    final controller=TextEditingController(text:_email.text.trim());
    final email=await showSurgeDialog<String>(context:context,builder:(dialogContext)=>AlertDialog(
      actionsOverflowDirection: VerticalDirection.up,
      title:const Text('Esqueci minha senha'),
      contentPadding: kKeyboardFormDialogPadding,
      content:KeyboardFormContent(child: Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        const Text('Informe o e-mail da sua conta. Vamos enviar um link para criar uma senha nova.'),
        const SizedBox(height:12),
        TextField(controller:controller,autofocus:true,keyboardType:TextInputType.emailAddress,autocorrect:false,decoration:const InputDecoration(labelText:'E-mail',prefixIcon:Icon(Icons.alternate_email))),
      ])),
      actions:abyssDialogActions([
        OutlinedButton(onPressed:()=>Navigator.pop(dialogContext),child:const Text('Cancelar')),
        FilledButton(onPressed:()=>Navigator.pop(dialogContext,controller.text.trim()),child:const Text('Enviar link')),
      ]),
    ));
    WidgetsBinding.instance.addPostFrameCallback((_)=>controller.dispose());
    if(email==null||!mounted)return;
    if(!email.contains('@')){setState((){_info=null;_error='Informe um e-mail válido.';});return;}
    _email.text=email;
    setState((){_loading=true;_error=null;_info=null;});
    try{
      await PasswordRecovery.request(email);
      if(mounted)setState(()=>_info=passwordRecoverySentMessage);
    }catch(e){
      if(mounted)setState(()=>_error=appErrorMessage(e)??genericErrorMessage);
    }
    if(mounted)setState(()=>_loading=false);
  }

  Future<void> _saveNewPassword() async{
    final session=_recovery;
    if(session==null)return;
    if(_newPassword.text.length<6){setState(()=>_error='Use uma senha com pelo menos 6 caracteres.');return;}
    if(_newPassword.text!=_confirmPassword.text){setState(()=>_error='As senhas não são iguais.');return;}
    setState((){_loading=true;_error=null;});
    try{
      await CloudService.updatePassword(session,_newPassword.text);
      final ok=await CloudService.hasAppAccess(session);
      if(!mounted)return;
      setState((){
        _recovery=null;
        _allowed=ok;
        _login=true;
        _error=ok?null:'Esta conta ainda não possui acesso ao Grimório.';
      });
      if(ok)showGrimorioNotice(context, passwordChangedMessage, kind: GrimorioNoticeKind.success);
    }catch(e){
      if(mounted)setState(()=>_error=appErrorMessage(e)??genericErrorMessage);
    }
    if(mounted)setState(()=>_loading=false);
  }

  Widget _newPasswordScreen(BuildContext context)=>Scaffold(key:const ValueKey('new-password'),body:SafeArea(child:Center(child:SingleChildScrollView(padding:const EdgeInsets.all(24),child:ConstrainedBox(
    constraints:const BoxConstraints(maxWidth:430),
    child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Icon(Icons.lock_reset_outlined,size:58,color:Theme.of(context).colorScheme.primary),
      const SizedBox(height:18),
      Text('Criar nova senha',textAlign:TextAlign.center,style:Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.w800)),
      const SizedBox(height:6),
      Text(_recovery?.email.isNotEmpty==true?'Conta: ${_recovery!.email}':'Escolha a senha nova da sua conta.',textAlign:TextAlign.center),
      const SizedBox(height:24),
      AutofillGroup(child:Column(children:[
        TextField(controller:_newPassword,obscureText:true,autofillHints:const [AutofillHints.newPassword],textInputAction:TextInputAction.next,decoration:const InputDecoration(labelText:'Senha nova',prefixIcon:Icon(Icons.lock_outline))),
        const SizedBox(height:12),
        TextField(controller:_confirmPassword,obscureText:true,autofillHints:const [AutofillHints.newPassword],textInputAction:TextInputAction.done,onSubmitted:(_)=>_saveNewPassword(),decoration:const InputDecoration(labelText:'Confirmar senha',prefixIcon:Icon(Icons.lock_outline))),
      ])),
      if(_error!=null)...[const SizedBox(height:12),Text(_error!,style:TextStyle(color:Theme.of(context).colorScheme.error))],
      const SizedBox(height:18),
      FilledButton.icon(onPressed:_saveNewPassword,icon:const Icon(Icons.check),label:const Text('Salvar senha')),
      const SizedBox(height:6),
      OutlinedButton(onPressed:()=>setState((){_recovery=null;_error=null;}),child:const Text('Cancelar')),
    ]),
  )))));

  Future<void> _check() async{
    setState((){_loading=true;_error=null;});
    try{
      final stored=await CloudService.loadSession();
      if(stored==null){
        if(mounted)setState(()=>_allowed=false);
      }else if(await CloudService.hasRecentValidatedAccess(stored)){
        // 2.18.0: sessão salva e acesso validado há menos de 7 dias: abre na
        // hora (internet fraca não segura a abertura) e confirma com o
        // servidor em segundo plano.
        if(mounted)setState(()=>_allowed=true);
        unawaited(_confirmInBackground());
      }else{
        final session=await CloudService.ensureSession();
        final ok=await CloudService.hasAppAccess(session);
        if(mounted)setState(()=>_allowed=ok);
      }
    }catch(e){
      final stored = await CloudService.loadSession();
      final offlineAllowed = stored != null && await CloudService.hasRecentValidatedAccess(stored);
      if(mounted){
        setState((){
          _allowed = offlineAllowed;
          _error = offlineAllowed ? null : e.toString().replaceFirst('Exception: ','');
        });
      }
    }finally{
      // 2.17.1: no finally, para valer mesmo se a leitura da sessão no catch
      // também falhar. 2.17.0: a primeira checagem acabou; o splash do
      // index.html sai depois do quadro com a tela inicial ou a de acesso.
      if(mounted)setState(()=>_loading=false);
      StartupSplash.gateReady();
    }
  }

  /// 2.18.0: confirmação do acesso depois de abrir na hora. O servidor diz
  /// que não há acesso, ou a sessão expirou: volta para a tela de acesso.
  /// Falha de rede (ou outro erro): continua no app.
  Future<void> _confirmInBackground() async{
    try{
      final session=await CloudService.ensureSession();
      final ok=await CloudService.hasAppAccess(session);
      if(!ok&&mounted)setState((){_allowed=false;_error=null;});
    }catch(e){
      if(CloudService.isConnectionError(e))return;
      final unauthorized=e is CloudRequestException&&e.isUnauthorized;
      if(unauthorized)await CloudService.signOut();
      // ensureSession já apaga a sessão quando ela expirou.
      final expired=unauthorized||await CloudService.loadSession()==null;
      if(expired&&mounted)setState((){_allowed=false;_error=sessionExpiredMessage;});
    }
  }

  Future<void> _signIn() async{
    if(_email.text.trim().isEmpty||_password.text.isEmpty)return;
    setState((){_loading=true;_error=null;});
    try{
      final session=await CloudService.signIn(_email.text,_password.text);
      final ok=await CloudService.hasAppAccess(session);
      if(!ok)throw Exception('Esta conta ainda não possui acesso ao Grimório.');
      if(mounted)setState(()=>_allowed=true);
    }catch(e){if(mounted)setState(()=>_error=e.toString().replaceFirst('Exception: ',''));}
    if(mounted)setState(()=>_loading=false);
  }

  /// "Criar conta" (1.3.72): mesmo fluxo do antigo convite, trocando o
  /// resgate do código por claim_rpg_open_access.
  Future<void> _createAccount() async{
    if(!_email.text.contains('@')){setState(()=>_error='Informe um e-mail válido.');return;}
    if(_password.text.length<6){setState(()=>_error='Use uma senha com pelo menos 6 caracteres.');return;}
    setState((){_loading=true;_error=null;});
    try{
      var session=await CloudService.ensureSession();
      final ok=await CloudService.claimOpenAccess(session);
      if(!ok)throw const AppMessageException('Não foi possível criar a conta agora. Tente novamente.');
      if(session.isAnonymous){
        session=await CloudService.protectAnonymousWithEmail(session,email:_email.text,password:_password.text);
      }
      final hasAccess = await CloudService.hasAppAccess(session);
      if (!hasAccess) throw const AppMessageException('Esta conta ainda não possui acesso ao Grimório.');
      if(mounted)setState(()=>_allowed=true);
    }catch(e){if(mounted)setState(()=>_error=createAccountErrorMessage(e));}
    if(mounted)setState(()=>_loading=false);
  }

  @override Widget build(BuildContext context){
    // 2.15.0: na checagem, só o fundo vazio na cor do tema (sem spinner).
    // 2.17.0: na abertura, a carta do index.html cobre este fundo.
    if(_loading)return ColoredBox(key:const ValueKey('access-gate-loading'),color:Theme.of(context).scaffoldBackgroundColor,child:const SizedBox.expand());
    if(_recovery!=null)return _newPasswordScreen(context);
    if(_allowed)return widget.child;
    return Scaffold(body:SafeArea(child:Center(child:SingleChildScrollView(padding:const EdgeInsets.all(24),child:ConstrainedBox(
      constraints:const BoxConstraints(maxWidth:430),
      child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Icon(Icons.auto_awesome_mosaic_outlined,size:58,color:Theme.of(context).colorScheme.primary),
        const SizedBox(height:18),
        Text('Grimório',textAlign:TextAlign.center,style:Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.w800)),
        const SizedBox(height:6),
        Text(_login?'Entre para acessar suas fichas.':'Crie sua conta para guardar suas fichas.',textAlign:TextAlign.center),
        const SizedBox(height:24),
        SegmentedButton<bool>(segments:const[
          ButtonSegment(value:true,label:Text('Entrar'),icon:Icon(Icons.login)),
          ButtonSegment(value:false,label:Text('Criar conta'),icon:Icon(Icons.person_add_alt_1_outlined)),
        ],selected:{_login},onSelectionChanged:(v)=>setState((){_login=v.first;_error=null;_info=null;})),
        const SizedBox(height:18),
        AutofillGroup(child:Column(children:[
        TextField(controller:_email,keyboardType:TextInputType.emailAddress,autocorrect:false,autofillHints:const [AutofillHints.username,AutofillHints.email],textInputAction:TextInputAction.next,decoration:const InputDecoration(labelText:'E-mail',prefixIcon:Icon(Icons.alternate_email))),
        const SizedBox(height:12),
        TextField(controller:_password,obscureText:true,autofillHints:const [AutofillHints.password],textInputAction:TextInputAction.done,onSubmitted:(_)=>_login?_signIn():_createAccount(),decoration:const InputDecoration(labelText:'Senha',prefixIcon:Icon(Icons.lock_outline))),
        ])),
        if(_error!=null)...[const SizedBox(height:12),Text(_error!,style:TextStyle(color:Theme.of(context).colorScheme.error))],
        if(_info!=null)...[const SizedBox(height:12),Text(_info!,key:const ValueKey('access-info'),textAlign:TextAlign.center)],
        const SizedBox(height:18),
        FilledButton.icon(onPressed:_login?_signIn:_createAccount,icon:Icon(_login?Icons.login:Icons.person_add_alt_1_outlined),label:Text(_login?'Entrar':'Criar conta')),
        if(_login)Align(alignment:Alignment.center,child:TextButton(onPressed:_forgotPassword,child:const Text('Esqueci minha senha'))),
        if(!_login)...[const SizedBox(height:10),Text('Você poderá usar o mesmo login no site/PWA em seus dispositivos.',textAlign:TextAlign.center,style:Theme.of(context).textTheme.bodySmall)],
        // Instalar o app (Web): botão no Android/Chrome, instrução no iPhone/iPad.
        const SizedBox(height:14),
        const InstallAppPrompt(),
      ]),
    )))));
  }
}
