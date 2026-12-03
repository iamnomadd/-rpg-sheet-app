import 'skill_tree_rules.dart';

class SkillTreeTemplates {
  static String _normalize(String value) => value
      .trim()
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('à', 'a')
      .replaceAll('â', 'a')
      .replaceAll('ã', 'a')
      .replaceAll('é', 'e')
      .replaceAll('ê', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ô', 'o')
      .replaceAll('õ', 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ç', 'c');

  /// A palavra [word] aparece inteira em [value] (já normalizado).
  static bool _hasWord(String value, String word) => RegExp('(^|[^a-z0-9])${RegExp.escape(word)}(\$|[^a-z0-9])').hasMatch(value);

  static String? templateKeyForClass(String className) {
    final value = _normalize(className);
    if (value.isEmpty) return null;
    // 1.3.101: as 8 classes do RPG pirata, por palavra inteira, antes de tudo
    // ("Líder da tripulação" é Líder; "Liderança" não).
    for (final key in _classTrees.keys) {
      if (_hasWord(value, key)) return key;
    }
    // 1.3.87: Pirata primeiro ("Pirata Atirador" é Pirata, não Pistoleiro).
    if (value.contains('pirata')) return 'pirata';
    const aliases = <String, List<String>>{
      'paladino': ['paladino', 'templario', 'cavaleiro sagrado'],
      'guerreiro': ['guerreiro', 'soldado', 'mercenario'],
      'lutador': ['lutador', 'pugilista', 'monge marcial'],
      'mago': ['mago', 'feiticeiro', 'bruxo', 'arcanista'],
      // 1.3.101: 'trapaceiro' e 'cacador' viraram classes próprias.
      'ladino': ['ladino', 'assassino', 'gatuno'],
      'arqueiro': ['arqueiro', 'ranger'],
      'clerigo': ['clerigo', 'sacerdote', 'curandeiro divino'],
      'barbaro': ['barbaro', 'berserker'],
      'investigador': ['investigador', 'detetive', 'perito'],
      'pistoleiro': ['pistoleiro', 'atirador', 'gunslinger'],
      'ocultista': ['ocultista', 'medium', 'exorcista'],
      'medico': ['medico', 'socorrista', 'paramedico'],
    };
    for (final entry in aliases.entries) {
      if (entry.value.any((alias) => value == alias || value.contains(alias))) return entry.key;
    }
    return null;
  }

  static String? templateLabelForClass(String className) {
    final key = templateKeyForClass(className);
    return key == null ? null : _labels[key];
  }

  static bool hasTemplate(String className) => templateKeyForClass(className) != null;

  /// Recurso usado no custo das habilidades do modelo (1.3.80):
  /// 1. o primeiro recurso cujo nome indique energia/magia (Energia, PM,
  ///    Pontos de Mana, Mana, PE, Pontos de Esforço, Estamina, Vigor, Ki,
  ///    Fôlego; sem acento e sem maiúsculas);
  /// 2. senão, o primeiro que não seja de vida nem Inspiração, Sorte,
  ///    XP/Experiência, Sanidade ou Defesa;
  /// 3. senão, null (sem custo).
  /// Só vale para novas gerações; árvores já geradas não mudam.
  static String? costResource(Iterable<String> resources) {
    const energy = {'energia', 'pm', 'pontos de mana', 'mana', 'pe', 'pontos de esforco', 'estamina', 'vigor', 'ki', 'folego'};
    const excluded = {'inspiracao', 'sorte', 'xp', 'experiencia', 'sanidade', 'defesa'};
    for (final resource in resources) {
      if (energy.contains(_normalize(resource))) return resource;
    }
    for (final resource in resources) {
      final key = _normalize(resource);
      final life = key == 'vida' || key == 'pv' || key == 'pontos de vida' || key.startsWith('pv ') || key.contains('vida');
      if (!life && !excluded.contains(key)) return resource;
    }
    return null;
  }

  /// Árvore completa do modelo da classe (1.3.79): nós e ramos. Todos os nós
  /// começam bloqueados. [resources] = recursos do sistema da ficha (para o
  /// custo). O que aparece na tela continua decidido pelo sistema.
  static ({List<Map<String, dynamic>> nodes, List<Map<String, dynamic>> branches}) generate(String className, {Iterable<String> resources = const []}) {
    final key = templateKeyForClass(className);
    if (key == 'pirata') return _generatePirate(resources);
    final classTree = key == null ? null : _classTrees[key];
    if (classTree != null) return _generateClassTree(key!, classTree, resources);
    final template = key == null ? null : _templates[key];
    if (key == null || template == null) return (nodes: <Map<String, dynamic>>[], branches: <Map<String, dynamic>>[]);
    final classIndex = _templates.keys.toList().indexOf(key);
    final branchIds = [for (var b = 0; b < template.branches.length; b++) 'template_${key}_ramo_${b + 1}'];
    final branches = [
      for (var b = 0; b < template.branches.length; b++)
        <String, dynamic>{
          'id': branchIds[b],
          'name': template.branches[b],
          // Cores diferentes em cada ramo (e variando entre as classes).
          'color': skillTreeBranchColors[(classIndex + b * 3) % skillTreeBranchColors.length].toARGB32(),
        },
    ];
    final resource = costResource(resources);
    final ids = List<String>.generate(template.skills.length, (index) => 'template_${key}_${index + 1}');
    int depth(int index) {
      var d = 1;
      var parent = template.skills[index].parent;
      while (parent != null) {
        d++;
        parent = template.skills[parent].parent;
      }
      return d;
    }

    final nodes = <Map<String, dynamic>>[
      for (var i = 0; i < template.skills.length; i++)
        () {
          final seed = template.skills[i];
          final cost = resource == null ? 0 : seed.cost;
          return <String, dynamic>{
            'id': ids[i],
            'name': seed.name,
            'description': seed.description,
            'parentId': seed.parent == null ? '' : ids[seed.parent!],
            'level': depth(i),
            'unlocked': false,
            'template': key,
            'branchId': branchIds[seed.branch],
            'rankTexts': [seed.talento, seed.facanha, seed.lenda],
            if (seed.exclusive) 'exclusiveGroup': 'template_${key}_escolha',
            'addToAbilities': true,
            'ability': <String, dynamic>{
              'category': seed.category,
              'damage': seed.damage,
              'cost': cost,
              'resource': cost > 0 ? resource : '',
              'durationType': 'instant',
              'turns': '',
            },
          };
        }(),
    ];
    return (nodes: nodes, branches: branches);
  }

  /// Nós do modelo da classe (ver [generate]).
  static List<Map<String, dynamic>> forClass(String className, {Iterable<String> resources = const []}) =>
      generate(className, resources: resources).nodes;

  static const _labels = <String, String>{
    'paladino': 'Paladino', 'guerreiro': 'Guerreiro', 'lutador': 'Lutador', 'mago': 'Mago',
    'ladino': 'Ladino', 'arqueiro': 'Arqueiro', 'clerigo': 'Clérigo', 'barbaro': 'Bárbaro',
    'investigador': 'Investigador', 'pistoleiro': 'Pistoleiro', 'ocultista': 'Ocultista', 'medico': 'Médico',
    'pirata': 'Pirata',
    'guardiao': 'Guardião', 'engenheiro': 'Engenheiro', 'trapaceiro': 'Trapaceiro', 'arauto': 'Arauto',
    'colosso': 'Colosso', 'brigao': 'Brigão', 'cacador': 'Caçador', 'lider': 'Líder',
  };

  /// Recurso do custo das 8 classes (1.3.101): o do sistema chamado Êxtase;
  /// senão, o de [costResource]; sem nenhum, null (custo 0).
  static String? classCostResource(Iterable<String> resources) {
    for (final resource in resources) {
      if (_normalize(resource) == 'extase') return resource;
    }
    return costResource(resources);
  }

  /// Árvore de uma das 8 classes (1.3.101): ramos "Início", "Ataque",
  /// "Defesa" e "Utilidade". O Início tem a passiva e a habilidade inicial, já
  /// desbloqueadas ('startUnlocked'); cada tier N põe um nó em cada um dos
  /// outros 3 ramos, no grupo exclusivo 'tierN' (escolha 1 entre 3). Todos os
  /// nós criam a habilidade ('addToAbilities'), com um nível só.
  static ({List<Map<String, dynamic>> nodes, List<Map<String, dynamic>> branches}) _generateClassTree(String key, _ClassTree tree, Iterable<String> resources) {
    final resource = classCostResource(resources);
    const branchSpecs = [('inicio', 'Início', 6), ('ataque', 'Ataque', 0), ('defesa', 'Defesa', 5), ('utilidade', 'Utilidade', 3)];
    final branches = <Map<String, dynamic>>[
      for (final (slug, name, color) in branchSpecs)
        {'id': 'template_${key}_ramo_$slug', 'name': name, 'color': skillTreeBranchColors[color].toARGB32()},
    ];
    Map<String, dynamic> node(String id, _ClassAbility ability, {required String branch, required int depth, String group = '', bool start = false}) {
      final passive = ability.category == 'Passiva';
      final cost = passive || resource == null ? 0 : 1;
      return <String, dynamic>{
        'id': 'template_${key}_$id',
        'name': ability.name,
        'description': passive ? '${tree.specialty} ${ability.description}' : ability.description,
        'parentId': '',
        'level': depth,
        'unlocked': start,
        if (start) 'rank': 1,
        if (start) 'startUnlocked': true,
        'template': key,
        'classTree': true,
        'branchId': 'template_${key}_ramo_$branch',
        if (group.isNotEmpty) 'exclusiveGroup': group,
        'addToAbilities': true,
        'ability': <String, dynamic>{
          'category': ability.category,
          'damage': passive ? '' : ability.damage,
          'cost': cost,
          'resource': cost > 0 ? resource : '',
          'durationType': passive ? '' : ability.duration,
          'turns': ability.duration == 'turns' ? ability.turns : '',
        },
      };
    }

    final nodes = <Map<String, dynamic>>[
      node('passiva', tree.passive, branch: 'inicio', depth: 1, start: true),
      node('inicial', tree.start, branch: 'inicio', depth: 1, start: true),
      for (var t = 0; t < tree.tiers.length; t++) ...[
        node('t${t + 2}_ataque', tree.tiers[t].attack, branch: 'ataque', depth: t + 2, group: 'tier${t + 2}'),
        node('t${t + 2}_defesa', tree.tiers[t].defense, branch: 'defesa', depth: t + 2, group: 'tier${t + 2}'),
        node('t${t + 2}_utilidade', tree.tiers[t].utility, branch: 'utilidade', depth: t + 2, group: 'tier${t + 2}'),
      ],
    ];
    return (nodes: nodes, branches: branches);
  }

  /// "Atualizar árvore" (1.3.102): numa árvore de uma das 8 classes, os nós
  /// dos tiers do modelo que ainda NÃO existem nela (tier inteiro ausente,
  /// por exemplo o tier 3 numa árvore gerada antes dele) e os ramos que
  /// faltam. Nós já existentes (e nós apagados de um tier que existe) não
  /// voltam; nada do que existe muda. Árvore de outra classe: nada.
  static ({List<Map<String, dynamic>> nodes, List<Map<String, dynamic>> branches}) missingClassTiers(
    List<Map<String, dynamic>> tree,
    List<Map<String, dynamic>> branches, {
    Iterable<String> resources = const [],
  }) {
    const empty = (nodes: <Map<String, dynamic>>[], branches: <Map<String, dynamic>>[]);
    final key = tree.where(nodeIsClassTree).map((n) => n['template']?.toString()).whereType<String>().firstOrNull;
    final classTree = key == null ? null : _classTrees[key];
    if (key == null || classTree == null) return empty;
    final generated = _generateClassTree(key, classTree, resources);
    final groups = {for (final n in tree) nodeGroup(n)};
    final ids = {for (final n in tree) nodeId(n)};
    final nodes = [
      for (final n in generated.nodes)
        if (nodeGroup(n).isNotEmpty && !groups.contains(nodeGroup(n)) && !ids.contains(nodeId(n))) n,
    ];
    if (nodes.isEmpty) return empty;
    final branchIds = {for (final b in branches) b['id']?.toString()};
    return (nodes: nodes, branches: [for (final b in generated.branches) if (!branchIds.contains(b['id'])) b]);
  }

  /// As 8 classes do RPG pirata (1.3.101). Para um tier novo, basta
  /// acrescentar um [_ClassTier] na lista (vira o grupo 'tierN').
  static const _classTrees = <String, _ClassTree>{
    'guardiao': _ClassTree(
      'Especialidade de Têmpera.',
      _ClassAbility.passive('Escudo do irmão', '1x por rodada, recebe no lugar um golpe dado num aliado ao lado e rola o bloqueio.'),
      _ClassAbility('Investida', 'Com sucesso, derruba ou empurra o alvo; com crítico, também atordoa. Depois, defende com −1 dado.'),
      [
        _ClassTier(
          _ClassAbility('Contra-golpe', 'Ao bloquear com sucesso, contra-ataca na hora; com parcial, +2 no próximo ataque contra ele.'),
          _ClassAbility('Muralha', 'Até seu próximo turno, você não se move e os aliados ao seu lado recebem −2 de dano.', duration: 'turns', turns: '1'),
          _ClassAbility('Escolta', 'Você e um aliado se movem juntos; ninguém pode atirar nele durante o movimento.'),
        ),
        _ClassTier(
          _ClassAbility('Retaliação', 'Até o fim da rodada, você ataca (sem gastar ação) quem atacar um aliado ao seu lado.', duration: 'turns', turns: '1'),
          _ClassAbility('Último bastião', '1x por luta, quando você ou um aliado ao lado cairia a 0 PV, ele fica com 1 PV.'),
          _ClassAbility('Segurar a linha', 'Segura uma porta, ponte ou passagem; enquanto você não se mover, ninguém passa sem vencer você num teste de Têmpera.', duration: ''),
        ),
      ],
    ),
    'engenheiro': _ClassTree(
      'Especialidade de Engenho.',
      _ClassAbility.passive('Terceiro olho', '1x por cena, o mestre revela um ponto fraco, rota ou perigo. Quem usar isso ganha +2.'),
      _ClassAbility('Gambiarra', 'Devolve 1 de Pacto a você ou a um aliado.'),
      [
        _ClassTier(
          _ClassAbility('Granada improvisada', 'Escolha fumaça (−1 dado nos ataques pela área), estilhaço (5 de dano; 3 no parcial) ou incendiária (queima 2 por turno).', damage: '5'),
          _ClassAbility('Barricada', 'Cobertura até o fim da luta (2 rodadas no parcial). Tiros contra quem está atrás: −1 dado.', duration: ''),
          _ClassAbility('Reparo de campanha', 'Conserta arma ou armadura; repara navio ou mecanismo (+3 no casco); ou sabota a arma de um inimigo (travada até ele gastar uma ação; no parcial, −1 dado no próximo uso).'),
        ),
        _ClassTier(
          _ClassAbility('Sobrecarga', 'A arma de um aliado ganha +3 de dano até o fim da luta (2 rodadas no parcial).', duration: ''),
          _ClassAbility('Blindagem', 'A armadura sua ou de um aliado ganha +1 de redução até o fim da luta (2 rodadas no parcial).', duration: ''),
          _ClassAbility('Mecanismo', 'Abre, trava ou desmonta qualquer mecanismo (fechadura, alçapão, roldana, canhão); com sucesso, sem barulho. Em combate, solta uma carga sobre os inimigos ou tranca uma saída.'),
        ),
      ],
    ),
    'trapaceiro': _ClassTree(
      'Especialidade de Malícia.',
      _ClassAbility.passive('Na sombra', '+1 dado contra quem não sabe onde você está. Depois de atacar, precisa se esconder de novo.'),
      _ClassAbility('Artimanha', 'Invente um truque. Com sucesso, o alvo fica cego ou atordoado; com parcial, −1 dado na ação dele.'),
      [
        _ClassTier(
          _ClassAbility('Punhalada nas costas', 'Atacando escondido, com sucesso o dano dobra.'),
          _ClassAbility('Sumiço', 'Some na hora, sem teste, até atacar.', duration: ''),
          _ClassAbility('Lábia', 'Convence alguém de uma mentira absurda. Com parcial, ele desconfia, mas hesita.'),
        ),
        _ClassTier(
          _ClassAbility('Facas no ar', 'Lâminas em até 3 alvos; com sucesso, todos levam o dano da arma; com parcial, só um.'),
          _ClassAbility('Isca', '1x por luta, o próximo ataque contra você acerta uma isca.', duration: ''),
          _ClassAbility('Disfarce', 'Passa por alguém comum; com sucesso, fica despercebido até agir. Em combate, os inimigos comuns não te atacam até você atacar.', duration: ''),
        ),
      ],
    ),
    'arauto': _ClassTree(
      'Especialidade de Sorte.',
      _ClassAbility.passive('Estrela-guia', 'Na rolagem de sorte, rola 2d20 e fica com o maior.'),
      _ClassAbility('Virar a maré', 'Rola de novo uma rolagem sua ou de um aliado. Se der falha, o mestre ganha uma complicação.'),
      [
        _ClassTier(
          _ClassAbility('Golpe do destino', 'Na sua rolagem, falha vira parcial e parcial vira sucesso. Vale em combate e em testes, sem rolar.'),
          _ClassAbility('Mau presságio', 'Na rolagem de um inimigo, crítico vira sucesso, sucesso vira parcial e parcial vira falha. Vale em combate e em testes, sem rolar.'),
          _ClassAbility('Bons ventos', 'Você ou um aliado soma o bônus de sorte a uma rolagem, mesmo em combate. Vale em combate e em testes, sem rolar.'),
        ),
        _ClassTier(
          _ClassAbility('Tiro de sorte', 'Se o próximo ataque acertar, a arma desperta sem gastar Pacto. Se errar, perde o Êxtase.', duration: ''),
          _ClassAbility('Por um fio', '1x por luta, um golpe que acertaria você ou um aliado vira falha.'),
          _ClassAbility('Sinal dos céus', 'Faz uma pergunta de sim ou não ao mestre sobre o que vai acontecer (resposta verdadeira, talvez enigmática), ou o grupo rola a sorte de novo.'),
        ),
      ],
    ),
    'colosso': _ClassTree(
      'Especialidade de Têmpera + Engenho.',
      _ClassAbility.passive('Filho da tormenta', 'Ignora as penalidades de clima, não pode ser derrubado nem empurrado e recebe −1 de dano do ambiente.'),
      _ClassAbility('Trovoada', 'Com sucesso, os inimigos colados no alvo são jogados para trás e atordoados; com parcial, só o alvo é jogado.'),
      [
        _ClassTier(
          _ClassAbility('Avalanche', 'Avança em linha; com sucesso, quem estiver no caminho cai e leva o dano da arma.'),
          _ClassAbility('Olho do furacão', 'Até o fim da próxima rodada, recebe −2 de dano e os inimigos colados só podem atacar você.', duration: 'turns', turns: '2'),
          _ClassAbility('Força bruta', '1x por cena, consegue um feito de força sem rolar (erguer um canhão, arrombar uma porta de ferro).'),
        ),
        _ClassTier(
          _ClassAbility('Terremoto', 'Com sucesso, os inimigos ao redor caem e levam metade do dano da arma; com parcial, só caem.'),
          _ClassAbility('Tempestade viva', 'Até o fim da luta, recebe −1 de dano de tudo, e quem te acerta corpo a corpo leva 2.', duration: ''),
          _ClassAbility('Carregar', 'Carrega um aliado caído ou um objeto enorme sem perder movimento. Em combate, arranca algo do cenário para usar como arma pesada ou cobertura.', duration: ''),
        ),
      ],
    ),
    'brigao': _ClassTree(
      'Especialidade de Têmpera + Malícia.',
      _ClassAbility.passive('Revide', 'Quando alguém te fere corpo a corpo, você ganha +2 no próximo ataque contra ele.'),
      _ClassAbility('Agarrão', 'Com sucesso, prende o alvo; com parcial, segura só até o fim do turno. Use o preso como escudo, arremesse-o ou jogue-o ao mar.'),
      [
        _ClassTier(
          _ClassAbility('Cabeçada', 'Com sucesso, o alvo fica atordoado; com parcial, desequilibrado. Você perde 2 PV.'),
          _ClassAbility('Casca grossa', 'Até o fim da próxima rodada, golpes corpo a corpo causam −2 de dano, e tiros também ativam o Revide.', duration: 'turns', turns: '2'),
          _ClassAbility('Intimidar', 'Com sucesso, um inimigo comum foge ou se rende; com parcial, ele tem −1 dado contra você.'),
        ),
        _ClassTier(
          _ClassAbility('Fúria de taverna', 'Ataca duas vezes neste turno; o segundo ataque com −1 dado.'),
          _ClassAbility('Queixo de ferro', 'Ignora a próxima condição que receber (atordoado, derrubado, cego ou desequilibrado).', duration: ''),
          _ClassAbility('Desafio', 'Fora do combate, ganha respeito ou informação numa disputa (queda de braço, aposta). Em combate, o desafiado só ataca você, e você ganha +2 contra ele.', duration: ''),
        ),
      ],
    ),
    'cacador': _ClassTree(
      'Especialidade de Engenho + Malícia.',
      _ClassAbility.passive('Ler a presa', 'Quando um inimigo repete um golpe que você já viu nesta luta, o alvo dele ganha +2 para se defender.'),
      _ClassAbility('Arapuca', 'Arme uma armadilha (com sucesso, prende ou derruba; com parcial, o inimigo perde o movimento) ou lace um alvo (com sucesso, preso; com parcial, lento).'),
      [
        _ClassTier(
          _ClassAbility('Marcar a presa', 'Até o fim da luta, o alvo não consegue se esconder de você e seus ataques contra ele causam +3 de dano.', duration: ''),
          _ClassAbility('Instinto', '1x por rodada, um golpe que você já leu cai uma faixa (sucesso vira parcial, parcial vira erro).'),
          _ClassAbility('Rastrear', 'Segue o rastro de qualquer pessoa ou criatura; com sucesso, descobre também uma fraqueza dela.'),
        ),
        _ClassTier(
          _ClassAbility('Na mira', 'Contra um inimigo que você leu ou marcou, seu próximo sucesso conta como crítico.', duration: ''),
          _ClassAbility('Antecipar', '1x por luta, quando for atacado, você age antes do golpe (ataca ou se move).'),
          _ClassAbility('Leitura completa', 'Em inimigos comuns ou de elite (não chefes), o mestre revela a fraqueza, a resistência e o próximo movimento. Fora do combate, revela os hábitos e as rotas de quem você rastreou.'),
        ),
      ],
    ),
    'lider': _ClassTree(
      'Especialidade versátil.',
      _ClassAbility.passive('Pau para toda obra', '1x por cena, rola qualquer teste com o seu melhor atributo.'),
      _ClassAbility('Fôlego', 'Por esta rodada, um aliado ignora as penalidades de dado e ganha +2 no próximo ataque.', duration: 'turns', turns: '1'),
      [
        _ClassTier(
          _ClassAbility('Ordem', 'Em vez de agir, você passa sua ação a um aliado, que age agora.'),
          _ClassAbility('Recuar em ordem', 'Todos os aliados se movem agora, sem gastar ação, e ganham +1 dado na próxima defesa.'),
          _ClassAbility('Moral alta', 'A tripulação ganha +1 dado para se manter firme até o fim do dia, ou você ou um aliado ganha +1 em todas as rolagens até o fim da cena.', duration: ''),
        ),
        _ClassTier(
          _ClassAbility('Fogo concentrado', 'Escolha um alvo; até o fim da rodada, os aliados que o atacarem causam +2 de dano.', duration: 'turns', turns: '1'),
          _ClassAbility('Cerrar fileiras', 'Até o fim da próxima rodada, um aliado que defender com sucesso contra-ataca na hora.', duration: 'turns', turns: '2'),
          _ClassAbility('Plano de ação', 'Fora do combate, todos ganham +1 no primeiro teste do plano. Em combate, você escolhe a ordem dos aliados na próxima rodada.'),
        ),
      ],
    ),
  };

  /// Recurso de vida (mesma regra do [costResource]).
  static bool _isLife(String resource) {
    final key = _normalize(resource);
    return key == 'vida' || key == 'pv' || key == 'pontos de vida' || key.startsWith('pv ') || key.contains('vida');
  }

  /// Árvore do Pirata (1.3.87): um ponto por ramo, gerado a partir dos
  /// recursos do sistema. Cada ponto sobe até 3 níveis e soma no máximo do
  /// recurso ('statBonus'); não cria habilidade.
  static ({List<Map<String, dynamic>> nodes, List<Map<String, dynamic>> branches}) _generatePirate(Iterable<String> resources) {
    final list = resources.toList();
    final life = list.where(_isLife).firstOrNull;
    final main = costResource(list.where((r) => !_isLife(r) && _normalize(r) != 'vigor' && _normalize(r) != 'resistencia'));
    final vigor = list.where((r) => _normalize(r) == 'vigor').firstOrNull;
    final resistance = list.where((r) => _normalize(r) == 'resistencia').firstOrNull;
    List<String> totals(int per, String name) => [for (var n = 1; n <= 3; n++) '+${n * per} $name'];
    final specs = <({String slug, String name, String description, List<String> texts, Map<String, dynamic> bonus, int color})>[
      if (life != null)
        (slug: 'vida', name: life, description: 'Couro curtido pelo sal e pelas brigas de porto.', texts: totals(5, life), bonus: {'resource': life, 'perRank': 5}, color: 0),
      if (main != null)
        (slug: 'recurso', name: main, description: 'Fôlego de quem atravessa tempestades.', texts: totals(3, main), bonus: {'resource': main, 'perRank': 3}, color: 5),
      (
        slug: 'vigor',
        name: vigor ?? 'Vigor',
        description: 'Pernas firmes no convés balançando.',
        texts: vigor != null ? totals(3, vigor) : const ['+1,5 m de deslocamento', '+3 m de deslocamento', '+4,5 m de deslocamento'],
        bonus: vigor != null ? {'resource': vigor, 'perRank': 3} : {'resource': '', 'movementPerRank': 1.5},
        color: 3,
      ),
      (
        slug: 'resistencia',
        name: resistance ?? 'Resistência',
        description: 'Aguenta o que derrubaria um marujo comum.',
        // 1.3.93: sem recurso de resistência, o texto diz o efeito (só nas
        // árvores geradas daqui em diante; as salvas não mudam).
        texts: resistance != null ? totals(3, resistance) : const ['Reduz 1 de dano recebido', 'Reduz 2 de dano recebido', 'Reduz 3 de dano recebido'],
        bonus: resistance != null ? {'resource': resistance, 'perRank': 3} : {'resource': ''},
        color: 1,
      ),
    ];
    final branches = <Map<String, dynamic>>[];
    final nodes = <Map<String, dynamic>>[];
    for (final spec in specs) {
      final branchId = 'template_pirata_ramo_${spec.slug}';
      branches.add({'id': branchId, 'name': spec.name, 'color': skillTreeBranchColors[spec.color].toARGB32()});
      nodes.add({
        'id': 'template_pirata_${spec.slug}',
        'name': spec.name,
        'description': spec.description,
        'parentId': '',
        'level': 1,
        'unlocked': false,
        'template': 'pirata',
        'branchId': branchId,
        'rankTexts': spec.texts,
        'statBonus': spec.bonus,
      });
    }
    return (nodes: nodes, branches: branches);
  }

  static const _templates = <String, _Template>{
    'paladino': _Template(
      ['Fé', 'Escudo', 'Julgamento'],
      [
        _Seed(0, 'Juramento', 'Passiva', 'Um ideal guia suas ações.', 'Ganha coragem ao seguir o juramento.', 'Aliados próximos também ganham coragem.', 'Nada consegue te amedrontar.'),
        _Seed(0, 'Mãos Restauradoras', 'Magia', 'Cura um aliado com um toque.', 'Cura ferimentos leves.', 'Cura ferimentos graves.', 'Também remove uma condição negativa.', parent: 0, cost: 1),
        _Seed(0, 'Purificação', 'Magia', 'Remove um mal que aflige um aliado.', 'Remove um veneno ou doença.', 'Remove qualquer condição negativa.', 'Protege o aliado contra novos males por um tempo.', parent: 1, cost: 2),
        _Seed(1, 'Postura Defensiva', 'Técnica', 'Prepara-se para receber golpes.', 'Fica mais difícil de acertar até o próximo turno.', 'Também protege um aliado ao lado.', 'Protege todos os aliados próximos.'),
        _Seed(1, 'Aura Protetora', 'Passiva', 'Aliados perto de você ficam mais seguros.', 'Aura pequena ao seu redor.', 'A aura fica maior.', 'A aura também reduz o dano mágico.', parent: 3),
        _Seed(1, 'Escudo da Fé', 'Magia', 'Cria uma barreira de luz.', 'A barreira protege você.', 'A barreira protege um aliado.', 'A barreira devolve parte do dano.', parent: 4, cost: 2),
        _Seed(2, 'Golpe Radiante', 'Habilidade', 'Ataque com energia sagrada.', 'Golpe extra de luz.', 'O golpe causa mais dano.', 'O golpe também cega o inimigo por um instante.', cost: 1, damage: '1d6'),
        _Seed(2, 'Desafio Sagrado', 'Técnica', 'Força um inimigo a lutar com você.', 'Um inimigo foca em você.', 'O inimigo também fica mais lento.', 'Dois inimigos focam em você.', parent: 6, exclusive: true),
        _Seed(2, 'Julgamento', 'Habilidade', 'Um golpe decisivo contra o mal.', 'Golpe forte contra um inimigo.', 'Golpe mais forte contra criaturas malignas.', 'O golpe pode derrubar o inimigo.', parent: 6, cost: 3, damage: '2d6', exclusive: true),
      ],
    ),
    'guerreiro': _Template(
      ['Armas', 'Resistência', 'Comando'],
      [
        _Seed(0, 'Treino com Armas', 'Passiva', 'Domina armas de combate.', 'Usa bem armas comuns.', 'Usa bem qualquer arma.', 'Seus ataques raramente erram.'),
        _Seed(0, 'Golpe Poderoso', 'Habilidade', 'Um ataque com toda a força.', 'Golpe forte.', 'O golpe causa mais dano.', 'O golpe também derruba o alvo.', parent: 0, cost: 1, damage: '1d8'),
        _Seed(0, 'Ataque Duplo', 'Técnica', 'Ataca duas vezes seguidas.', 'Dois ataques rápidos.', 'Os dois ataques causam mais dano.', 'Pode dividir os ataques entre dois alvos.', parent: 1, cost: 2, damage: '1d8'),
        _Seed(1, 'Pele Grossa', 'Passiva', 'Aguenta mais pancada.', 'Recebe um pouco menos de dano.', 'Recebe menos dano.', 'Ignora o primeiro golpe de cada combate.'),
        _Seed(1, 'Segundo Fôlego', 'Técnica', 'Recupera forças no meio da luta.', 'Recupera um pouco de vida.', 'Recupera mais vida.', 'Também remove o cansaço.', parent: 3, cost: 1),
        _Seed(1, 'Última Resistência', 'Passiva', 'Continua lutando quando deveria cair.', 'Fica de pé uma vez por combate.', 'Fica de pé com mais vida.', 'Fica de pé e ganha um ataque extra.', parent: 4),
        _Seed(2, 'Grito de Guerra', 'Habilidade', 'Um grito que anima o grupo.', 'Aliados ganham coragem.', 'Aliados também atacam melhor.', 'Inimigos fracos fogem.', cost: 1),
        _Seed(2, 'Proteger Aliado', 'Técnica', 'Toma um golpe no lugar de um aliado.', 'Recebe um ataque por um aliado.', 'Recebe menos dano ao proteger.', 'Contra-ataca quem atacou o aliado.', parent: 6, exclusive: true),
        _Seed(2, 'Ordem de Ataque', 'Técnica', 'Manda um aliado atacar agora.', 'Um aliado ataca fora da vez.', 'O ataque do aliado causa mais dano.', 'Dois aliados atacam fora da vez.', parent: 6, cost: 2, exclusive: true),
      ],
    ),
    'lutador': _Template(
      ['Punhos', 'Corpo', 'Fluxo'],
      [
        _Seed(0, 'Punhos Firmes', 'Passiva', 'Luta bem sem armas.', 'Socos causam dano como uma arma.', 'Socos causam mais dano.', 'Socos quebram pedra e madeira.'),
        _Seed(0, 'Sequência Rápida', 'Técnica', 'Vários golpes em pouco tempo.', 'Dois golpes rápidos.', 'Três golpes rápidos.', 'Os golpes também atordoam.', parent: 0, cost: 1, damage: '1d6'),
        _Seed(0, 'Golpe Atordoante', 'Técnica', 'Um golpe que deixa o alvo tonto.', 'O alvo perde a próxima ação.', 'Funciona em alvos maiores.', 'O alvo fica tonto por mais tempo.', parent: 1, cost: 2, damage: '1d6'),
        _Seed(1, 'Corpo Treinado', 'Passiva', 'Corpo forte e resistente.', 'Recebe menos dano de golpes.', 'Também resiste a venenos.', 'Também resiste a magia.'),
        _Seed(1, 'Esquiva', 'Técnica', 'Desvia de um ataque no último instante.', 'Desvia de um ataque.', 'Desvia e fica perto do atacante.', 'Desvia e contra-ataca.', parent: 3),
        _Seed(1, 'Pele de Ferro', 'Passiva', 'Golpes leves quase não machucam.', 'Ignora dano pequeno.', 'Ignora mais dano.', 'Armas comuns quase não te ferem.', parent: 4),
        _Seed(2, 'Respiração', 'Habilidade', 'Concentra-se e recupera o fôlego.', 'Recupera um pouco de energia.', 'Recupera mais energia.', 'Também cura um pouco de vida.', cost: 1),
        _Seed(2, 'Postura da Pedra', 'Técnica', 'Fica firme como uma rocha.', 'Não pode ser derrubado.', 'Também recebe menos dano.', 'Quem te atacar se machuca.', parent: 6, cost: 1, exclusive: true),
        _Seed(2, 'Postura do Vento', 'Técnica', 'Move-se leve como o vento.', 'Anda mais rápido.', 'Pode correr pelas paredes.', 'Fica quase impossível de acertar.', parent: 6, cost: 1, exclusive: true),
      ],
    ),
    'mago': _Template(
      ['Fogo', 'Proteção', 'Saber'],
      [
        _Seed(0, 'Faísca', 'Magia', 'Lança uma pequena chama.', 'Chama pequena num alvo.', 'A chama causa mais dano.', 'A chama atinge dois alvos.', cost: 1, damage: '1d6'),
        _Seed(0, 'Bola de Fogo', 'Magia', 'Explosão de fogo numa área.', 'Explosão numa área pequena.', 'Explosão numa área grande.', 'O fogo continua queimando no chão.', parent: 0, cost: 3, damage: '2d6'),
        _Seed(0, 'Muralha de Chamas', 'Magia', 'Ergue uma parede de fogo.', 'Parede curta por pouco tempo.', 'Parede longa.', 'A parede dura até o fim do combate.', parent: 1, cost: 3),
        _Seed(1, 'Escudo Arcano', 'Magia', 'Uma barreira mágica te protege.', 'Bloqueia um ataque fraco.', 'Bloqueia um ataque forte.', 'Também protege um aliado.', cost: 1),
        _Seed(1, 'Contramágica', 'Magia', 'Desfaz uma magia inimiga.', 'Desfaz uma magia fraca.', 'Desfaz qualquer magia comum.', 'Devolve a magia para quem lançou.', parent: 3, cost: 2),
        _Seed(1, 'Teleporte Curto', 'Magia', 'Some e aparece perto dali.', 'Teleporta poucos passos.', 'Teleporta mais longe.', 'Leva um aliado junto.', parent: 4, cost: 2),
        _Seed(2, 'Estudo Arcano', 'Passiva', 'Conhece muito sobre magia.', 'Reconhece magias comuns.', 'Reconhece qualquer magia.', 'Sabe como desfazer magias antigas.'),
        _Seed(2, 'Familiar', 'Magia', 'Invoca um pequeno ajudante mágico.', 'Um bichinho que observa por você.', 'O bichinho entrega objetos.', 'O bichinho lança magias simples.', parent: 6, cost: 1, exclusive: true),
        _Seed(2, 'Mente Ampliada', 'Passiva', 'Guarda mais energia mágica.', 'Ganha um pouco mais de energia.', 'Ganha mais energia.', 'Recupera energia com um descanso curto.', parent: 6, exclusive: true),
      ],
    ),
    'ladino': _Template(
      ['Sombra', 'Truques', 'Esperteza'],
      [
        _Seed(0, 'Passo Silencioso', 'Passiva', 'Move-se sem fazer barulho.', 'Passos sem som.', 'Também não deixa rastros.', 'Nem animais percebem sua presença.'),
        _Seed(0, 'Ataque Furtivo', 'Habilidade', 'Golpe extra contra quem não te vê.', 'Golpe extra contra quem não te vê.', 'O golpe extra causa mais dano.', 'O golpe extra também ignora parte da armadura.', parent: 0, damage: '1d6'),
        _Seed(0, 'Desaparecer', 'Técnica', 'Some de vista por um instante.', 'Some até o fim do turno.', 'Some e se move sem ser visto.', 'Fica invisível até atacar.', parent: 1, cost: 1),
        _Seed(1, 'Mãos Leves', 'Passiva', 'Furta e abre fechaduras com facilidade.', 'Abre fechaduras simples.', 'Abre qualquer fechadura comum.', 'Furta até o que está sendo vigiado.'),
        _Seed(1, 'Veneno na Lâmina', 'Técnica', 'A arma envenena o alvo.', 'Envenena o próximo golpe.', 'O veneno dura mais.', 'O veneno também enfraquece o alvo.', parent: 3, cost: 2, exclusive: true),
        _Seed(1, 'Bomba de Fumaça', 'Técnica', 'Cria fumaça e facilita a fuga.', 'Fumaça numa área pequena.', 'Fumaça numa área grande.', 'A fumaça também confunde quem está dentro.', parent: 3, cost: 2, exclusive: true),
        _Seed(2, 'Olhos Atentos', 'Passiva', 'Nota detalhes que os outros perdem.', 'Percebe armadilhas simples.', 'Percebe portas e passagens secretas.', 'Quase nunca é pego de surpresa.'),
        _Seed(2, 'Lábia', 'Habilidade', 'Convence os outros com conversa.', 'Engana guardas e curiosos.', 'Engana pessoas desconfiadas.', 'Faz um inimigo acreditar que é amigo.', parent: 6),
        _Seed(2, 'Plano de Fuga', 'Técnica', 'Sempre tem uma saída pronta.', 'Foge do combate sem ser atacado.', 'Leva um aliado junto na fuga.', 'Todo o grupo foge sem ser seguido.', parent: 7, cost: 1),
      ],
    ),
    'arqueiro': _Template(
      ['Mira', 'Floresta', 'Flechas'],
      [
        _Seed(0, 'Olho de Águia', 'Passiva', 'Enxerga longe e com detalhes.', 'Vê alvos distantes.', 'Ataques de longe erram menos.', 'Acerta alvos quase escondidos.'),
        _Seed(0, 'Tiro Certeiro', 'Habilidade', 'Um disparo cuidadoso e preciso.', 'Disparo preciso.', 'O disparo causa mais dano.', 'O disparo atinge um ponto fraco.', parent: 0, cost: 1, damage: '1d8'),
        _Seed(0, 'Tiro Perfurante', 'Técnica', 'A flecha atravessa o primeiro alvo.', 'Atinge dois alvos em linha.', 'Atinge três alvos em linha.', 'Também atravessa escudos.', parent: 1, cost: 2, damage: '1d8'),
        _Seed(1, 'Rastreador', 'Passiva', 'Segue rastros na natureza.', 'Segue rastros recentes.', 'Segue rastros antigos.', 'Sabe quantos passaram e para onde foram.'),
        _Seed(1, 'Camuflagem', 'Técnica', 'Some na vegetação.', 'Fica difícil de ver parado.', 'Fica difícil de ver andando.', 'Ataca sem revelar onde está.', parent: 3, cost: 1),
        _Seed(1, 'Companheiro Animal', 'Habilidade', 'Um animal leal te acompanha.', 'O animal ajuda a vigiar.', 'O animal ajuda no combate.', 'O animal protege você de ataques.', parent: 4),
        _Seed(2, 'Disparo Rápido', 'Técnica', 'Atira mais de uma vez.', 'Dois disparos no turno.', 'Três disparos no turno.', 'Os disparos podem ir para alvos diferentes.', cost: 1, damage: '1d6'),
        _Seed(2, 'Chuva de Flechas', 'Técnica', 'Muitas flechas sobre uma área.', 'Flechas numa área pequena.', 'Flechas numa área grande.', 'Inimigos na área ficam presos no lugar.', parent: 6, cost: 3, damage: '1d6', exclusive: true),
        _Seed(2, 'Flecha Marcada', 'Técnica', 'Marca um alvo para o grupo.', 'Aliados acertam o alvo mais fácil.', 'O alvo marcado não consegue se esconder.', 'Aliados causam mais dano no alvo.', parent: 6, cost: 2, exclusive: true),
      ],
    ),
    'clerigo': _Template(
      ['Cura', 'Luz', 'Fé'],
      [
        _Seed(0, 'Cura Leve', 'Magia', 'Fecha feridas com uma prece.', 'Cura um pouco um aliado.', 'Cura mais.', 'Cura dois aliados de uma vez.', cost: 1),
        _Seed(0, 'Restauração', 'Magia', 'Remove males do corpo.', 'Remove um veneno ou doença.', 'Remove qualquer condição negativa.', 'Também devolve a força perdida.', parent: 0, cost: 2),
        _Seed(0, 'Milagre', 'Magia', 'Um pedido atendido pelos deuses.', 'Cura muito um aliado.', 'Cura todo o grupo.', 'Traz de volta um aliado que acabou de cair.', parent: 1, cost: 3),
        _Seed(1, 'Chama Sagrada', 'Magia', 'Fogo divino sobre um inimigo.', 'Atinge um inimigo.', 'Causa mais dano a mortos-vivos.', 'Atinge dois inimigos.', cost: 1, damage: '1d6'),
        _Seed(1, 'Expulsar Mortos', 'Magia', 'Afasta mortos-vivos com fé.', 'Mortos-vivos fracos fogem.', 'Mortos-vivos fortes também fogem.', 'Mortos-vivos fracos são destruídos.', parent: 3, cost: 2),
        _Seed(1, 'Luz do Dia', 'Magia', 'Cria uma luz forte e sagrada.', 'Ilumina uma grande área.', 'A luz afasta criaturas das trevas.', 'A luz fere criaturas das trevas.', parent: 4, cost: 2),
        _Seed(2, 'Oração', 'Habilidade', 'Pede ajuda aos deuses.', 'Recebe um sinal ou conselho.', 'Aliados ganham coragem.', 'Recebe uma resposta clara.'),
        _Seed(2, 'Bênção', 'Magia', 'Protege e fortalece os aliados.', 'Um aliado fica mais forte.', 'Dois aliados ficam mais fortes.', 'Todo o grupo fica mais forte.', parent: 6, cost: 1, exclusive: true),
        _Seed(2, 'Santuário', 'Magia', 'Ninguém consegue atacar o protegido.', 'Protege um aliado por pouco tempo.', 'Protege por mais tempo.', 'Protege todo o grupo por um instante.', parent: 6, cost: 2, exclusive: true),
      ],
    ),
    'barbaro': _Template(
      ['Fúria', 'Selvagem', 'Força'],
      [
        _Seed(0, 'Fúria', 'Habilidade', 'Entra em um estado de raiva.', 'Bate mais forte durante a fúria.', 'Também recebe menos dano na fúria.', 'A fúria dura até o fim do combate.', cost: 1),
        _Seed(0, 'Golpe Brutal', 'Habilidade', 'Um golpe pesado e sem cuidado.', 'Golpe forte.', 'O golpe causa mais dano.', 'O golpe derruba o alvo.', parent: 0, cost: 1, damage: '1d10'),
        _Seed(0, 'Fúria Imparável', 'Passiva', 'Nada te para enquanto está com raiva.', 'Não pode ser derrubado na fúria.', 'Ignora medo e confusão na fúria.', 'Continua lutando mesmo muito ferido.', parent: 1),
        _Seed(1, 'Instinto', 'Passiva', 'Sente o perigo antes de ver.', 'Difícil de pegar de surpresa.', 'Age primeiro no combate.', 'Sente inimigos escondidos por perto.'),
        _Seed(1, 'Corrida Selvagem', 'Técnica', 'Corre muito rápido.', 'Anda o dobro.', 'Atravessa terreno difícil sem parar.', 'Ataca ao final da corrida.', parent: 3, cost: 1),
        _Seed(1, 'Rugido', 'Habilidade', 'Um rugido que assusta inimigos.', 'Um inimigo fica com medo.', 'Vários inimigos ficam com medo.', 'Inimigos fracos fogem.', parent: 4, cost: 2),
        _Seed(2, 'Corpo Robusto', 'Passiva', 'Muito forte e resistente.', 'Carrega muito peso.', 'Recebe menos dano.', 'Ganha mais vida.'),
        _Seed(2, 'Arremesso', 'Técnica', 'Joga objetos ou inimigos longe.', 'Joga um objeto pesado.', 'Joga um inimigo.', 'Joga um inimigo contra outro.', parent: 6, cost: 1, damage: '1d8', exclusive: true),
        _Seed(2, 'Aguentar Tudo', 'Passiva', 'Resiste a dor e cansaço.', 'Resiste ao cansaço.', 'Também resiste a venenos.', 'Ignora a primeira condição negativa.', parent: 6, exclusive: true),
      ],
    ),
    'investigador': _Template(
      ['Observação', 'Conversa', 'Dedução'],
      [
        _Seed(0, 'Olhar Analítico', 'Passiva', 'Vê detalhes que os outros não veem.', 'Nota detalhes estranhos.', 'Nota pistas escondidas.', 'Nada numa cena passa despercebido.'),
        _Seed(0, 'Leitura de Pistas', 'Habilidade', 'Liga pistas entre si.', 'Liga duas pistas.', 'Descobre o que falta na cena.', 'Sabe a ordem dos fatos.', parent: 0),
        _Seed(0, 'Reconstrução da Cena', 'Habilidade', 'Imagina o que aconteceu no local.', 'Entende o que houve.', 'Sabe quantos estavam lá.', 'Sabe quem fez e como.', parent: 1, cost: 1),
        _Seed(1, 'Entrevista', 'Habilidade', 'Faz as perguntas certas.', 'Consegue respostas simples.', 'Consegue respostas de quem não quer falar.', 'Descobre segredos sem a pessoa perceber.'),
        _Seed(1, 'Percepção de Mentira', 'Passiva', 'Percebe quando mentem.', 'Nota mentiras óbvias.', 'Nota mentiras bem contadas.', 'Sabe qual parte é mentira.', parent: 3),
        _Seed(1, 'Contatos', 'Habilidade', 'Conhece gente que ajuda.', 'Um contato com informações.', 'Contatos em vários lugares.', 'Um contato influente ajuda o grupo.', parent: 4),
        _Seed(2, 'Pesquisa', 'Habilidade', 'Acha informação em arquivos e registros.', 'Acha informações comuns.', 'Acha informações raras.', 'Acha o que alguém tentou esconder.'),
        _Seed(2, 'Teoria do Caso', 'Habilidade', 'Monta uma hipótese sobre o caso.', 'O mestre confirma uma suspeita.', 'O mestre confirma duas suspeitas.', 'Descobre o próximo passo do culpado.', parent: 6, cost: 2, exclusive: true),
        _Seed(2, 'Palpite Certeiro', 'Passiva', 'Um palpite que costuma acertar.', 'Recebe uma pista quando trava.', 'A pista é mais útil.', 'Sabe quando está no caminho errado.', parent: 6, exclusive: true),
      ],
    ),
    'pistoleiro': _Template(
      ['Saque', 'Precisão', 'Estilo'],
      [
        _Seed(0, 'Saque Rápido', 'Passiva', 'Puxa a arma num instante.', 'Saca sem perder tempo.', 'Age primeiro no combate.', 'Atira antes de qualquer um.'),
        _Seed(0, 'Dois Alvos', 'Técnica', 'Atira em dois inimigos de uma vez.', 'Um tiro em cada alvo.', 'Os tiros causam mais dano.', 'Atira em três alvos.', parent: 0, cost: 1, damage: '1d6'),
        _Seed(0, 'Leque de Balas', 'Técnica', 'Esvazia a arma em vários alvos.', 'Atinge inimigos à frente.', 'Atinge mais inimigos.', 'Inimigos atingidos ficam com medo.', parent: 1, cost: 3, damage: '1d6'),
        _Seed(1, 'Mira Fria', 'Passiva', 'Mantém a calma ao atirar.', 'Erra menos sob pressão.', 'Erra menos de longe.', 'Quase nunca erra.'),
        _Seed(1, 'Tiro Certeiro', 'Habilidade', 'Um disparo cuidadoso.', 'Disparo preciso.', 'O disparo causa mais dano.', 'O disparo desarma o alvo.', parent: 3, cost: 1, damage: '1d8'),
        _Seed(1, 'Ricochete', 'Técnica', 'A bala bate numa parede e acerta o alvo.', 'Acerta alvos atrás de cobertura.', 'A bala ricocheteia em dois alvos.', 'Acerta alvos que você não vê.', parent: 4, cost: 2, damage: '1d6'),
        _Seed(2, 'Recarga Ágil', 'Passiva', 'Recarrega muito rápido.', 'Recarrega sem perder a ação.', 'Recarrega duas armas.', 'Nunca fica sem tiro no combate.'),
        _Seed(2, 'Tiro de Supressão', 'Técnica', 'Obriga inimigos a se esconder.', 'Inimigos param de avançar.', 'Inimigos não atacam no turno.', 'Aliados atacam enquanto eles se escondem.', parent: 6, cost: 2, exclusive: true),
        _Seed(2, 'Duelo', 'Técnica', 'Desafia um inimigo para um duelo.', 'Ataca melhor contra o desafiado.', 'Recebe menos dano dele.', 'Um tiro derruba o desafiado se ele estiver fraco.', parent: 6, cost: 2, exclusive: true),
      ],
    ),
    'ocultista': _Template(
      ['Véu', 'Rituais', 'Mente'],
      [
        _Seed(0, 'Sensibilidade Oculta', 'Passiva', 'Sente presenças sobrenaturais.', 'Sente que algo estranho está perto.', 'Sabe de onde vem.', 'Sabe o que é.'),
        _Seed(0, 'Canalizar Presença', 'Habilidade', 'Conversa com uma presença do além.', 'Faz uma pergunta simples.', 'Faz várias perguntas.', 'A presença ajuda o grupo.', parent: 0, cost: 1),
        _Seed(0, 'Mestre do Véu', 'Magia', 'Abre uma passagem para o outro lado.', 'Vê o outro lado por um instante.', 'Atravessa por um momento.', 'Leva aliados junto.', parent: 1, cost: 3),
        _Seed(1, 'Símbolo de Proteção', 'Magia', 'Desenha um símbolo que protege.', 'Protege uma pessoa.', 'Protege uma sala.', 'Criaturas do além não entram.', cost: 1),
        _Seed(1, 'Círculo de Contenção', 'Magia', 'Prende uma criatura num círculo.', 'Prende uma criatura fraca.', 'Prende uma criatura forte.', 'Prende por muito mais tempo.', parent: 3, cost: 2),
        _Seed(1, 'Banimento', 'Magia', 'Expulsa uma criatura do além.', 'Expulsa uma criatura fraca.', 'Expulsa uma criatura forte.', 'A criatura não pode voltar.', parent: 4, cost: 3, damage: '2d6'),
        _Seed(2, 'Leitura Ritual', 'Habilidade', 'Entende símbolos e rituais estranhos.', 'Lê símbolos comuns.', 'Lê símbolos raros.', 'Sabe como desfazer um ritual.'),
        _Seed(2, 'Resistência Mental', 'Passiva', 'Mantém a mente firme diante do horror.', 'Resiste ao medo.', 'Resiste ao controle da mente.', 'Ajuda um aliado a se recuperar do medo.', parent: 6, exclusive: true),
        _Seed(2, 'Conhecimento Proibido', 'Passiva', 'Sabe segredos que poucos sabem.', 'Conhece criaturas raras.', 'Sabe suas fraquezas.', 'Sabe como derrotá-las.', parent: 6, exclusive: true),
      ],
    ),
    'medico': _Template(
      ['Atendimento', 'Emergência', 'Farmácia'],
      [
        _Seed(0, 'Primeiros Socorros', 'Habilidade', 'Trata ferimentos rapidamente.', 'Para um sangramento.', 'Cura um pouco de vida.', 'Cura e remove a dor.'),
        _Seed(0, 'Tratamento de Campo', 'Habilidade', 'Cuida de um aliado em plena luta.', 'Cura um aliado.', 'Cura mais.', 'Cura dois aliados.', parent: 0, cost: 1),
        _Seed(0, 'Salvar Vida', 'Habilidade', 'Traz de volta quem está quase morrendo.', 'Estabiliza um aliado caído.', 'O aliado levanta com pouca vida.', 'O aliado levanta com bastante vida.', parent: 1, cost: 3),
        _Seed(1, 'Triagem', 'Passiva', 'Sabe quem precisa de ajuda primeiro.', 'Vê quem está pior.', 'Atende mais rápido.', 'Atende dois de uma vez.'),
        _Seed(1, 'Controle de Hemorragia', 'Técnica', 'Estanca um sangramento grave.', 'Para um sangramento.', 'Para vários sangramentos.', 'Impede novos sangramentos por um tempo.', parent: 3, cost: 1),
        _Seed(1, 'Mãos Firmes', 'Passiva', 'Trabalha bem sob pressão.', 'Não erra com pressa.', 'Não erra sob ataque.', 'Nunca erra um tratamento.', parent: 4),
        _Seed(2, 'Farmacologia', 'Passiva', 'Conhece remédios e venenos.', 'Reconhece remédios comuns.', 'Prepara remédios simples.', 'Prepara antídotos raros.'),
        _Seed(2, 'Estimulante', 'Técnica', 'Uma injeção que dá energia.', 'Aliado ganha energia.', 'Aliado também age mais rápido.', 'Aliado ignora o cansaço.', parent: 6, cost: 2, exclusive: true),
        _Seed(2, 'Anestésico', 'Técnica', 'Um remédio que tira a dor ou faz dormir.', 'Tira a dor de um aliado.', 'Faz um inimigo ficar lento.', 'Faz um inimigo dormir.', parent: 6, cost: 2, exclusive: true),
      ],
    ),
  };
}

/// Ramos e habilidades de um modelo de classe.
class _Template {
  final List<String> branches;
  final List<_Seed> skills;
  const _Template(this.branches, this.skills);
}

/// Uma habilidade do modelo: ramo, nome, categoria, descrição de uma frase e
/// os textos de Talento, Façanha e Lenda. [parent] = índice da habilidade
/// anterior (do mesmo ramo); [exclusive] = parte da escolha "uma das duas".
class _Seed {
  final int branch;
  final String name;
  final String category;
  final String description;
  final String talento;
  final String facanha;
  final String lenda;
  final int? parent;
  final int cost;
  final String damage;
  final bool exclusive;

  const _Seed(this.branch, this.name, this.category, this.description, this.talento, this.facanha, this.lenda,
      {this.parent, this.cost = 0, this.damage = '', this.exclusive = false});
}

/// Uma das 8 classes do RPG pirata (1.3.101): frase da especialidade (início
/// da descrição da passiva; 1.3.102: a frase inteira, para o Líder ser
/// "Especialidade versátil."), passiva, habilidade inicial e os tiers (o
/// primeiro é o tier 2).
class _ClassTree {
  final String specialty;
  final _ClassAbility passive;
  final _ClassAbility start;
  final List<_ClassTier> tiers;
  const _ClassTree(this.specialty, this.passive, this.start, this.tiers);
}

/// Um tier: o nó de cada ramo (escolha 1 entre 3).
class _ClassTier {
  final _ClassAbility attack;
  final _ClassAbility defense;
  final _ClassAbility utility;
  const _ClassTier(this.attack, this.defense, this.utility);
}

/// Dados da habilidade de um nó. [duration]: 'instant', 'turns' (com
/// [turns]) ou '' (sem duração).
class _ClassAbility {
  final String name;
  final String description;
  final String category;
  final String duration;
  final String turns;
  final String damage;
  const _ClassAbility(this.name, this.description, {this.duration = 'instant', this.turns = '', this.damage = ''}) : category = 'Habilidade';
  const _ClassAbility.passive(this.name, this.description)
      : category = 'Passiva',
        duration = '',
        turns = '',
        damage = '';
}
