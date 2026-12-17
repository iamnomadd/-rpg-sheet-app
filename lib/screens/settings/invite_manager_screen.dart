import 'package:flutter/material.dart';
import '../../widgets/abyss_dropdown.dart';
import 'package:flutter/services.dart';

import '../../app/abyss_theme.dart';
import '../../services/cloud_service.dart';
import '../../utils/error_message.dart';
import '../../app/wide_layout.dart';
import '../../widgets/grimorio_notice.dart';
import '../../widgets/danger_button.dart';
import '../../widgets/short_buttons.dart';
import '../../widgets/keyboard_form.dart';
import '../../widgets/surge_dialog.dart';

class InviteManagerScreen extends StatefulWidget {
  const InviteManagerScreen({super.key});
  @override
  State<InviteManagerScreen> createState()=>_InviteManagerScreenState();
}

class _InviteManagerScreenState extends State<InviteManagerScreen> {
  CloudSession? _session;
  List<Map<String,dynamic>> _items=[];
  bool _loading=true;
  String? _error;

  @override
  void initState(){super.initState();_load();}

  Future<void> _load() async {
    setState((){_loading=true;_error=null;});
    try{
      final s=await CloudService.ensureSession();
      if(!await CloudService.isAppAdmin(s)) throw Exception('Esta conta não possui acesso administrativo.');
      final items=await CloudService.listInvitesAdmin(s);
      if(mounted)setState((){_session=s;_items=items;_loading=false;});
    }catch(e){if(mounted)setState((){_error=e.toString().replaceFirst('Exception: ','');_loading=false;});}
  }

  Future<void> _create() async {
    final label=TextEditingController();
    int uses=1,days=0;
    final ok=await showSurgeDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setLocal)=>AlertDialog(
      actionsOverflowDirection: VerticalDirection.up,
      title:const Text('Novo convite'),
      contentPadding: kKeyboardFormDialogPadding,
      content:KeyboardFormContent(child: Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:label,decoration:const InputDecoration(labelText:'Identificação',hintText:'Ex.: João')),
        const SizedBox(height:12),
        AbyssDropdownField<int>(style: abyssFieldValueStyle(context), value:uses,decoration:const InputDecoration(labelText:'Quantidade de usos'),
          items:[1,2,5,10].map((v)=>DropdownMenuItem(value:v,child:Text('$v'))).toList(),onChanged:(v)=>setLocal(()=>uses=v??1)),
        const SizedBox(height:12),
        AbyssDropdownField<int>(style: abyssFieldValueStyle(context), value:days,decoration:const InputDecoration(labelText:'Validade'),
          items:const [DropdownMenuItem(value:0,child:Text('Sem expiração')),DropdownMenuItem(value:7,child:Text('7 dias')),DropdownMenuItem(value:30,child:Text('30 dias'))],
          onChanged:(v)=>setLocal(()=>days=v??0)),
      ])),
      actions:abyssDialogActions([OutlinedButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancelar')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Criar convite'))]),
    )));
    if(ok!=true||_session==null)return;
    try{
      final exp=days==0?null:DateTime.now().toUtc().add(Duration(days:days));
      final code=await CloudService.createInviteAdmin(_session!,label:label.text,maxUses:uses,expiresAt:exp);
      if(!mounted)return;
      await Clipboard.setData(ClipboardData(text:code));
      showGrimorioNotice(context, 'Convite $code criado e copiado.', kind: GrimorioNoticeKind.success);
      await _load();
    }catch(e){
      debugPrint('Criar convite falhou: $e');
      final appMessage=appErrorMessage(e);
      if(mounted)showGrimorioNotice(context, appMessage==null?genericErrorMessage:'Erro: $appMessage', kind: GrimorioNoticeKind.error);
    }
  }

  Future<void> _revoke(Map<String,dynamic> item) async {
    if(_session==null)return;
    final ok=await showSurgeDialog<bool>(context:context,builder:(ctx)=>AlertDialog(actionsOverflowDirection: VerticalDirection.up, title:const Text('Revogar convite?'),
      content:Text('O código ${item['code']} deixará de aceitar novos acessos.'),
      actions:abyssDialogActions([OutlinedButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancelar')),
        DangerButton(onPressed:()=>Navigator.pop(ctx,true),label:'Revogar',icon:const Icon(Icons.link_off))])));
    if(ok==true){await CloudService.revokeInviteAdmin(_session!,item['id'].toString());await _load();}
  }

  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Gerenciar convites'),actions:[IconButton(onPressed:_load,icon:const Icon(Icons.refresh))]),
    floatingActionButton:_loading||_error!=null?null:FloatingActionButton.extended(onPressed:_create,icon:const Icon(Icons.add),label:const Text('Novo convite')),
    body:CenteredContent(child: _loading?const Center(child:CircularProgressIndicator()):_error!=null?Center(child:Padding(padding:const EdgeInsets.all(24),child:Text(_error!,textAlign:TextAlign.center))):
      _items.isEmpty?const Center(child:Text('Nenhum convite criado.')):
      ListView.separated(padding:const EdgeInsets.fromLTRB(16,16,16,96),itemCount:_items.length,separatorBuilder:(_,__)=>const SizedBox(height:8),itemBuilder:(ctx,i){
        final x=_items[i]; final revoked=x['revoked_at']!=null; final used=(x['uses']??0) as int; final max=(x['max_uses']??1) as int;
        final expired=x['expires_at']!=null && (DateTime.tryParse(x['expires_at'].toString())?.isBefore(DateTime.now().toUtc())??false);
        final active=!revoked&&!expired&&used<max;
        return Card(child:ListTile(
          leading:Icon(active?Icons.confirmation_number_outlined:Icons.block_outlined),
          title:Text(x['code']?.toString()??''),
          subtitle:Text('${(x['label']??'').toString().isEmpty?'Sem identificação':x['label']} • $used/$max uso(s) • ${active?'Ativo':revoked?'Revogado':expired?'Expirado':'Esgotado'}'),
          onTap:()=>Clipboard.setData(ClipboardData(text:x['code']?.toString()??'')).then((_){if(mounted)showGrimorioNotice(context, 'Código copiado.', kind: GrimorioNoticeKind.success);}),
          trailing:active?IconButton(tooltip:'Revogar',onPressed:()=>_revoke(x),icon:const Icon(Icons.block)):null,
        ));
      })),
  );
}
