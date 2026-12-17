import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../app/abyss_art_size.dart';

/// Tipo de ação para escolher a ilustração.
enum ActionArtKind { spell, ability, weapon, item }

/// Escolhe uma das 60 ilustrações de `assets/icons/action/` (só usadas no tema
/// Abissal). 2.14.0: em magias e habilidades a prioridade é nome → categoria
/// → descrição; a mesma escolha dá a silhueta da árvore
/// ([skillSilhouettePath]: o arquivo tem o mesmo nome da arte).
///
/// Um termo só casa no INÍCIO de uma palavra: 'arco' casa "arco longo" e "arcos", mas não "barco"; 'mente' não
/// casa "rapidamente". Nada é salvo: a arte é calculada na hora de exibir.
class ActionArtResolver {
  const ActionArtResolver._();

  static const folder = 'assets/icons/action/';

  /// Os 60 arquivos de arte (sem a pasta): os 36 originais + 24 novos.
  static const files = <String>[
    'spell_fire', 'spell_lightning', 'spell_ice', 'spell_poison', 'spell_heal', 'spell_shield',
    'spell_blood', 'spell_death', 'spell_shadow', 'spell_light', 'spell_water', 'spell_wind',
    'spell_earth', 'spell_nature', 'spell_portal', 'spell_sleep', 'spell_fear', 'spell_mind',
    'spell_sound', 'spell_time', 'spell_gravity', 'spell_magic_generic', 'ability_technique',
    'ability_passive', 'item_pistol', 'item_shotgun', 'item_sword', 'item_dagger', 'item_bow',
    'item_axe', 'item_staff', 'item_armor', 'item_potion', 'item_ammo', 'item_accessory', 'item_tool',
    // 24 novos
    'spell_arcane', 'spell_curse', 'spell_blessing', 'spell_bind', 'spell_invisibility', 'spell_summon',
    'spell_transform', 'spell_flight', 'spell_vision', 'spell_enchanted_weapon', 'spell_dispel', 'spell_cloud',
    'item_club', 'item_mace', 'item_hammer', 'item_spear', 'item_trident', 'item_grenade',
    'item_scroll', 'item_book', 'item_food', 'item_map', 'item_coins', 'item_torch',
  ];

  /// Arquivos de OUTRAS pastas de arte do app que o resolvedor também pode
  /// devolver (1.3.85). Com '/', o nome leva a subpasta de assets/icons/.
  static const otherFolderFiles = <String>[
    'skills/skill_investigation', 'skills/skill_diplomacy', 'skills/skill_deception', 'skills/skill_animal_handling',
    'skills/skill_reflexes', 'skills/skill_athletics', 'skills/skill_aim', 'skills/skill_intimidation',
    'skills/skill_stealth', 'skills/skill_war', 'skills/skill_medicine', 'skills/skill_will',
    'skills/skill_mysticism', 'skills/skill_religion', 'skills/skill_thievery', 'skills/skill_perception',
    'skills/skill_performance', 'skills/skill_technology', 'skills/skill_gambling', 'skills/skill_generic',
    'resources/res_fury', 'resources/res_thirst', 'sections/section_inventory',
  ];

  /// 'skills/skill_aim' → assets/icons/skills/skill_aim.webp; sem '/', a pasta
  /// das ações como sempre.
  static String path(String file) => file.contains('/') ? 'assets/icons/$file.webp' : '$folder$file.webp';

  /// As 21 categorias de magia, na ordem do antigo detector de ícones
  /// (removido na 1.3.69; 'bras' trocado por 'brasa'/'brasas').
  static const spellTerms = <(String, List<String>)>[
    ('spell_fire', ['fogo', 'chama', 'incend', 'inferno', 'brasa', 'brasas', 'combust', 'flame', 'fire']),
    ('spell_lightning', ['raio', 'relamp', 'trovao', 'choque', 'eletric', 'lightning', 'thunder']),
    ('spell_ice', ['gelo', 'congel', 'neve', 'nevasca', 'geada', 'frio', 'glacial', 'ice', 'frost']),
    ('spell_poison', ['veneno', 'tox', 'acido', 'corros', 'poison', 'toxic']),
    ('spell_heal', ['cura', 'curar', 'regenera', 'restaura', 'recupera vida', 'heal', 'healing']),
    ('spell_shield', ['escudo', 'barreira', 'protec', 'armadura magica', 'ward', 'shield']),
    ('spell_blood', ['sangue', 'hemorrag', 'blood', 'sangu']),
    ('spell_death', ['morte', 'necrom', 'cadaver', 'morto', 'esqueleto', 'zumbi', 'death', 'undead']),
    // 2.14.0: 'sombri' (sombrio, sombria) antes do 'som' do som.
    ('spell_shadow', ['sombra', 'sombri', 'treva', 'escurid', 'noturno', 'shadow', 'darkness']),
    ('spell_light', ['luz', 'solar', 'sagrado', 'divino', 'radiante', 'holy', 'light', 'radiant']),
    ('spell_water', ['agua', 'onda', 'mare', 'oceano', 'chuva', 'water', 'wave']),
    ('spell_wind', ['vento', 'tornado', 'furacao', 'rajada', 'air', 'wind']),
    ('spell_earth', ['terra', 'pedra', 'rocha', 'terremoto', 'montanha', 'earth', 'stone']),
    ('spell_nature', ['natureza', 'planta', 'raiz', 'espinho', 'vinha', 'floresta', 'nature', 'plant']),
    ('spell_portal', ['portal', 'teleport', 'teleporte', 'dimens', 'transloc', 'blink']),
    ('spell_sleep', ['sono', 'dorm', 'sonho', 'dream', 'sleep']),
    ('spell_fear', ['medo', 'terror', 'panico', 'horror', 'fear']),
    ('spell_mind', ['mente', 'mental', 'psiqu', 'ilus', 'encant', 'telepat', 'mind', 'psychic', 'illusion']),
    ('spell_sound', ['som', 'grito', 'musica', 'voz', 'silencio', 'sound', 'sonic']),
    ('spell_time', ['tempo', 'cron', 'acelera', 'lentidao', 'parar o tempo', 'time']),
    ('spell_gravity', ['gravidade', 'gravit', 'peso', 'gravity']),
  ];

  /// Termos comuns em texto de regra ("Soma 2 ao dano", "somente", "no mesmo
  /// tempo"...) que só valem no NOME, nunca na descrição. Todos os outros
  /// termos (inclusive curtos, como gelo, fogo, raio) valem nos dois.
  static const descriptionExcluded = {'som', 'voz', 'luz', 'tempo', 'peso', 'vinha', 'terra', 'cura', 'curar', 'onda', 'agua', 'mare'};

  static final List<(String, List<String>)> _spellTermsForDescription = [
    for (final (file, terms) in spellTerms) (file, [for (final t in terms) if (!descriptionExcluded.contains(t)) t]),
  ];

  /// Termos fracos no NOME: só valem se nenhuma outra categoria casar
  /// ("Raio de Gelo" é gelo; "Raio" sozinho é raio).
  static const weakNameTerms = <(String, List<String>)>[
    ('spell_lightning', ['raio']),
    ('spell_water', ['onda', 'chuva']),
    ('spell_wind', ['rajada']),
  ];

  /// Radicais a mais por categoria, só para o NOME (nunca a descrição).
  static const nameOnlyExtra = <String, List<String>>{
    'spell_fire': ['infern', 'abras', 'ardent', 'esquent', 'calor'],
    'spell_lightning': ['choc'],
    'spell_ice': ['granizo', 'gelad'],
    'spell_poison': ['fetid', 'doenc', 'contag', 'pestil', 'acid'],
    'spell_heal': ['reviv', 'ressusc'],
    'spell_shield': ['protet', 'proteg', 'invulner'],
    'spell_death': ['mort', 'necrot'],
    'spell_shadow': ['escur'],
    'spell_light': ['sagrad', 'divin', 'lunar', 'radian'],
    'spell_sound': ['trovej', 'estrond', 'despedac'],
    'spell_mind': ['enfeit', 'hipno', 'loucur', 'confus', 'domin', 'pensament', 'telecin'],
    'spell_nature': ['inset', 'arvore', 'fruto'],
    'spell_time': ['velocid'],
    'spell_fear': ['pavor', 'assust'],
  };

  /// Categorias novas de magia: só pelo NOME, depois das de elemento.
  static const newSpellTerms = <(String, List<String>)>[
    ('spell_arcane', ['arcan', 'missil', 'misseis', 'runa', 'sigilo']),
    ('spell_curse', ['maldi', 'maleficio', 'praga', 'bruxar', 'vodu']),
    ('spell_blessing', ['bencao', 'abenco', 'bendi', 'benzer', 'inspir']),
    ('spell_bind', ['prend', 'algema', 'enred', 'amarr', 'imobiliz', 'teia', 'corrent']),
    ('spell_invisibility', ['invisi', 'camufl', 'furtiv']),
    ('spell_summon', ['invoc', 'conjur', 'convoc', 'familiar']),
    ('spell_transform', ['transform', 'metamorf', 'polimorf', 'disfarc', 'encolh', 'agigant']),
    ('spell_flight', ['voo', 'voar', 'voand', 'flutu', 'levit', 'salto', 'pulo']),
    ('spell_vision', ['visao', 'enxerg', 'olho', 'clarivid', 'detect', 'revel', 'adivinh', 'vidente', 'visao no escuro']),
    ('spell_enchanted_weapon', ['arma magica', 'arma sagrada', 'arma espiritual', 'arma elemental', 'lamina']),
    ('spell_dispel', ['dissip', 'anul', 'contrafeit', 'neutraliz', 'banir', 'banim', 'purific', 'exorc', 'desfaz']),
    ('spell_cloud', ['nuvem', 'nevoa', 'neblina', 'fumaca', 'bruma', 'miasma']),
  ];

  /// Elementos para o NOME: os termos de sempre (sem os fracos) + os radicais
  /// só de nome.
  static final List<(String, List<String>)> _spellTermsForName = [
    for (final (file, terms) in spellTerms)
      (file, [
        for (final t in terms)
          if (!weakNameTerms.any((weak) => weak.$2.contains(t))) t,
        ...?nameOnlyExtra[file],
      ]),
  ];

  /// Expressões (termos com espaço) das categorias novas: avaliadas ANTES dos
  /// elementos ("Arma Sagrada" é arma encantada, não luz).
  static final List<(String, List<String>)> _newSpellPhrases = [
    for (final (file, terms) in newSpellTerms) (file, [for (final t in terms) if (t.contains(' ')) t]),
  ];

  /// Elementos no nome de HABILIDADES: sem o radical 'mort' ("Golpe Mortal"
  /// não é magia de morte).
  static final List<(String, List<String>)> _abilityTermsForName = [
    for (final (file, terms) in _spellTermsForName) (file, [for (final t in terms) if (t != 'mort') t]),
  ];

  static const weaponTerms = <(String, List<String>)>[
    ('item_pistol', ['pistola', 'revolver', 'garrucha', 'pederneira', 'flintlock', 'pistol']),
    ('item_shotgun', ['escopeta', 'espingarda', 'mosquete', 'arcabuz', 'bacamarte', 'trabuco', 'carabina', 'rifle', 'fuzil', 'musket', 'shotgun']),
    ('item_sword', ['espada', 'sabre', 'cutelo', 'machete', 'alfange', 'florete', 'rapieira', 'cimitarra', 'katana', 'cutlass', 'sword', 'saber']),
    ('item_dagger', ['faca', 'adaga', 'punhal', 'estilete', 'canivete', 'dagger', 'knife']),
    ('item_bow', ['arco', 'besta', 'bow', 'crossbow']),
    ('item_axe', ['machado', 'machadinha', 'tomahawk', 'alabarda', 'axe']),
    ('item_staff', ['cajado', 'bastao', 'varinha', 'cetro', 'staff', 'wand', 'bordao']),
    // Novas (depois das que já existiam).
    ('item_club', ['clava', 'porrete', 'cacete']),
    ('item_mace', ['maca']),
    ('item_hammer', ['martelo', 'marreta', 'malho']),
    ('item_spear', ['lanca', 'pique']),
    ('item_trident', ['tridente']),
    ('item_grenade', ['granada', 'bomba']),
  ];

  /// Na descrição de armas, 'lanca' não vale ("lança uma rajada"...).
  static final List<(String, List<String>)> _weaponTermsForDescription = [
    for (final (file, terms) in weaponTerms) (file, [for (final t in terms) if (t != 'lanca') t]),
  ];

  /// Itens novos de "Outro", só pelo NOME.
  static const newItemTerms = <(String, List<String>)>[
    ('item_scroll', ['pergaminho']),
    ('item_book', ['livro', 'grimorio', 'tomo', 'diario']),
    ('item_food', ['comida', 'racao', 'pao', 'fruta', 'carne', 'banquete']),
    ('item_map', ['mapa']),
    ('item_torch', ['tocha', 'lanterna', 'lampiao']),
    ('item_coins', ['moeda', 'ouro']),
  ];

  /// Consumíveis: checados pelo NOME antes do ícone genérico de poção.
  static const consumableTerms = <(String, List<String>)>[
    ('item_grenade', ['granada', 'bomba']),
    ('item_scroll', ['pergaminho']),
    ('item_food', ['comida', 'racao', 'pao', 'fruta', 'carne', 'banquete']),
  ];

  static const shieldTerms = ['escudo', 'broquel', 'shield'];
  static const armorTerms = ['armadura', 'couraca', 'peitoral', 'elmo', 'capacete', 'cota de malha', 'armor', 'helmet'];

  static const itemTerms = <(String, List<String>)>[
    ('item_potion', ['pocao', 'elixir', 'frasco', 'tonico', 'antidoto', 'potion']),
    ('item_ammo', ['municao', 'bala', 'balas', 'polvora', 'cartucho', 'projetil']),
    ('item_accessory', ['amuleto', 'anel', 'colar', 'medalhao', 'talisma', 'pingente', 'joia', 'amulet', 'ring']),
    ('item_tool', ['martelo', 'chave', 'ferramenta', 'picareta', 'alicate', 'tool']),
  ];

  // ---- 1.3.85: tabelas novas, só pelo NOME. Ficam DEPOIS de todas as
  // checagens de antes (nome e descrição), logo antes do ícone de reserva:
  // nada que já casava muda de ícone. Dentro de cada tabela, os termos com
  // espaço vêm antes dos simples.

  /// Magias (kind spell e ability), depois dos elementos e das categorias novas.
  static const extraSpellTerms = <(String, List<String>)>[
    ('spell_portal', ['teletransport', 'passo nebuloso']),
    ('spell_mind', ['imagem espelhada', 'nublar', 'sugest', 'comando', 'perturb']),
    ('spell_dispel', ['contramag']),
    ('spell_vision', ['identific', 'aviso', 'marca do cacador']),
    ('spell_blessing', ['orientac']),
    ('spell_death', ['matar', 'desintegr', 'decaden', 'definh']),
    ('spell_shield', ['santuario', 'resistencia a', 'contencao']),
    ('spell_arcane', ['seta', 'leque cromatico', 'polariz', 'manancial']),
    ('spell_flight', ['queda']),
    ('spell_heal', ['cicatriz', 'vitalid']),
    ('spell_lightning', ['eletro']),
    ('spell_blood', ['hemo']),
    ('spell_curse', ['amaldi']),
    ('spell_enchanted_weapon', ['arma atroz']),
  ];

  /// Habilidades (kind ability, categoria diferente de 'Magia'): depois das
  /// magias novas e antes do ícone de reserva.
  static const abilityExtraTerms = <(String, List<String>)>[
    ('skills/skill_investigation', ['leitura de pistas', 'pista', 'pesquis', 'investig', 'teoria', 'reconstru']),
    ('skills/skill_diplomacy', ['entrevist', 'contato']),
    ('skills/skill_deception', ['labia', 'blefe']),
    ('skills/skill_animal_handling', ['companheiro animal']),
    ('skills/skill_reflexes', ['esquiv']),
    ('skills/skill_athletics', ['corrid', 'escalad']),
    ('skills/skill_aim', ['tiro', 'tiros', 'disparo', 'flecha marcada', 'dois alvos', 'leque de balas', 'ricochet', 'arremess']),
    ('skills/skill_intimidation', ['rugido', 'intimid']),
    ('skills/skill_stealth', ['desaparec', 'plano de fuga']),
    ('skills/skill_war', ['ordem de ataque', 'duelo', 'tatic']),
    ('skills/skill_medicine', ['primeiros socorros', 'tratamento', 'salvar vida', 'estimul']),
    ('skills/skill_will', ['respira', 'concentr']),
    ('skills/skill_mysticism', ['ritual', 'veu', 'canalizar']),
    ('skills/skill_religion', ['oracao', 'milagre', 'prece']),
    ('resources/res_fury', ['furia']),
  ];

  /// Armas a mais, só pelo NOME (a descrição segue com as regras de antes).
  static const extraWeaponTerms = <(String, List<String>)>[
    ('item_sword', ['montante']),
    ('item_mace', ['mangual', 'estrela da manha']),
    ('item_spear', ['azagaia', 'dardo', 'glaive', 'arpao']),
    ('item_axe', ['foice', 'gadanho']),
    ('item_club', ['nunchaku', 'taco']),
    ('item_shotgun', ['submetralhadora', 'metralhadora']),
    ('item_hammer', ['picareta de guerra']),
    ('item_bow', ['funda']),
    ('ability_technique', ['soqueira', 'manopla']),
    ('skills/skill_intimidation', ['chicote']),
  ];

  /// Itens de "Outro", só pelo NOME. As frases (com espaço) vêm ANTES de
  /// [itemTerms] ("ferramentas de ladrão" não é ferramenta genérica); os
  /// termos de uma palavra, DEPOIS de [newItemTerms].
  static const extraItemTerms = <(String, List<String>)>[
    ('skills/skill_thievery', ['ferramentas de ladrao', 'kit de ladino', 'cadeado', 'gazua']),
    ('skills/skill_medicine', ['primeiros socorros', 'kit medico', 'herbalismo', 'bandag']),
    ('skills/skill_religion', ['simbolo sagrado', 'relicario', 'incenso']),
    ('spell_arcane', ['foco arcano', 'componentes']),
    ('skills/skill_deception', ['kit de disfarce', 'disfarce']),
    ('item_tool', ['pe de cabra']),
    ('skills/skill_athletics', ['corda', 'gancho']),
    ('sections/section_inventory', ['mochila', 'bolsa']),
    ('item_food', ['racoes', 'vinho', 'cerveja', 'hidromel']),
    ('resources/res_thirst', ['cantil', 'odre']),
    ('item_potion', ['oleo']),
    ('spell_bind', ['corrente', 'algema']),
    ('spell_vision', ['espelho']),
    ('skills/skill_perception', ['luneta', 'binoculo']),
    ('skills/skill_investigation', ['lupa']),
    ('skills/skill_performance', ['alaude', 'instrumento', 'flauta', 'violao', 'lira', 'tambor']),
    ('skills/skill_technology', ['celular', 'radio', 'notebook', 'computador', 'tablet', 'drone']),
    ('item_accessory', ['gema', 'pedra preciosa']),
    ('item_torch', ['vela']),
    ('skills/skill_gambling', ['baralho', 'cartas']),
    ('skills/skill_generic', ['dados']),
  ];

  /// 2.14.0: palavras comuns de RPG em português (plural e gênero entram
  /// pelo início da palavra: 'escudo' casa "escudos", 'curativ' casa
  /// "curativo" e "curativa"). Só depois de todas as tabelas de nome de
  /// antes, então nada que já casava muda de arte.
  static const ptNameTerms = <(String, List<String>)>[
    ('spell_fire', ['queim', 'fogueira', 'igne', 'labared', 'ardente', 'ardor']),
    ('spell_lightning', ['trovo', 'tempest', 'faisca', 'eletri', 'fulmin']),
    ('spell_ice', ['gelid', 'invern', 'cristal de gelo', 'polar']),
    ('spell_poison', ['peconh', 'envenen', 'venenos', 'pestilen']),
    ('spell_heal', ['curativ', 'curandeir', 'sarar', 'remedi', 'restaur', 'revigor', 'renov']),
    ('spell_shield', ['escud', 'defes', 'defensiv', 'defend', 'bloquei', 'barreir', 'protetor', 'protetora', 'guarda', 'muralha', 'egide']),
    ('spell_shadow', ['obscur', 'penumbr', 'trevos', 'noite', 'noturn']),
    ('spell_light', ['lumin', 'brilh', 'clarao', 'aurora', 'celest', 'santo', 'santa']),
    ('spell_death', ['necro', 'cadaveric', 'sepulcr', 'tumul', 'alma penada', 'espectr', 'fantasm']),
    ('spell_water', ['aqua', 'aquatic', 'maremot', 'torrent', 'cascata', 'mar']),
    ('spell_wind', ['ventan', 'ciclone', 'vendaval', 'brisa', 'sopro', 'tufao']),
    ('spell_earth', ['sism', 'tremor', 'rochos', 'pedregu', 'areia', 'lama', 'cristal']),
    ('spell_nature', ['druid', 'cipo', 'folha', 'flor', 'selvag', 'animal', 'fera', 'bosque']),
    ('spell_sleep', ['adormec', 'sonolen', 'torpor']),
    ('spell_fear', ['temor', 'apavor', 'aterror', 'amedront', 'assombr']),
    ('spell_mind', ['psion', 'controle mental', 'persuas', 'charme', 'seduc']),
    ('spell_sound', ['sonor', 'cancao', 'canto', 'eco', 'ressoa', 'berro']),
    ('spell_time', ['temporal', 'pressa', 'rapidez', 'lentid']),
    ('spell_blessing', ['benca', 'graca', 'favor divino', 'aura']),
    ('spell_curse', ['maldit', 'agouro', 'feitic']),
    ('spell_summon', ['chamad', 'evoc', 'aliado espiritual']),
    ('spell_transform', ['forma selvagem', 'mutac', 'muta']),
    ('spell_bind', ['raiz que prende', 'paralis', 'atordo']),
    ('spell_vision', ['percep', 'sentido', 'vigia', 'olhar']),
  ];

  /// 2.14.0: habilidades (não Magia), depois de [ptNameTerms].
  static const ptAbilityTerms = <(String, List<String>)>[
    ('skills/skill_stealth', ['furtividade', 'escond', 'sorrat', 'emboscad', 'sombras']),
    ('skills/skill_athletics', ['atlet', 'acrobac', 'agilidade', 'investida', 'carga', 'forca bruta']),
    ('skills/skill_aim', ['mira', 'pontaria', 'atirador', 'atiradora', 'precis']),
    ('skills/skill_medicine', ['medic', 'cirurg', 'enfermag']),
    ('skills/skill_diplomacy', ['diploma', 'negoci', 'carism', 'lideranc']),
    ('skills/skill_deception', ['engan', 'mentir', 'mentira', 'trapac', 'blef']),
    ('skills/skill_investigation', ['rastre', 'rastro', 'dedu', 'analis']),
    ('skills/skill_intimidation', ['ameac', 'brado']),
    ('skills/skill_war', ['guerr', 'estrateg', 'combate', 'batalha', 'formacao']),
    ('skills/skill_will', ['vontade', 'determin', 'disciplin', 'meditac', 'foco']),
    ('skills/skill_mysticism', ['mistic', 'ocult', 'esoter']),
    ('skills/skill_religion', ['religi', 'devoc', 'sacerd', 'clerig', 'fe inabalavel']),
    ('skills/skill_reflexes', ['reflex', 'desvi', 'aparar', 'contra-ataque']),
    ('skills/skill_animal_handling', ['adestr', 'montaria', 'domar']),
    ('resources/res_fury', ['raiva', 'frenesi', 'berserk', 'colera']),
  ];

  /// Na descrição valem só os termos de [ptNameTerms] que não aparecem em
  /// texto de regra comum ("fora de combate", "uma aura de 3 m"...).
  static const ptDescriptionExcluded = {
    'guarda', 'noite', 'santo', 'santa', 'aqua', 'mar', 'areia', 'lama', 'cristal', 'flor', 'folha', 'animal', 'fera',
    'eco', 'canto', 'pressa', 'temporal', 'graca', 'aura', 'chamad', 'muta', 'percep', 'sentido', 'vigia', 'olhar',
    'restaur', 'renov', 'defes', 'defend', 'bloquei', 'brisa', 'sopro', 'tremor', 'selvag', 'bosque', 'feitic',
  };

  static final List<(String, List<String>)> _ptDescriptionTerms = [
    for (final (file, terms) in ptNameTerms) (file, [for (final t in terms) if (!ptDescriptionExcluded.contains(t)) t]),
  ];

  /// Termos que só casam como PALAVRA INTEIRA ("Tirolesa" não é tiro, "Tacada"
  /// não é taco, "Velocidade" não é vela, "Fundação" não é funda).
  static const wholeWordTerms = {'tiro', 'tiros', 'taco', 'vela', 'dados', 'funda', 'lira', 'mar', 'eco', 'aura', 'fera', 'foco', 'pressa'};

  static List<(String, List<String>)> _split(List<(String, List<String>)> table, {required bool phrases}) => [
        for (final (file, terms) in table) (file, [for (final t in terms) if (t.contains(' ') == phrases) t]),
      ];

  static final _extraSpellPhrases = _split(extraSpellTerms, phrases: true);
  static final _extraSpellWords = _split(extraSpellTerms, phrases: false);
  static final _abilityExtraPhrases = _split(abilityExtraTerms, phrases: true);
  static final _abilityExtraWords = _split(abilityExtraTerms, phrases: false);
  static final _extraWeaponPhrases = _split(extraWeaponTerms, phrases: true);
  static final _extraWeaponWords = _split(extraWeaponTerms, phrases: false);
  static final _extraItemPhrases = _split(extraItemTerms, phrases: true);
  static final _extraItemWords = _split(extraItemTerms, phrases: false);

  static String? _extraSpell(String name) => _first(_extraSpellPhrases, name) ?? _first(_extraSpellWords, name);
  static String? _abilityExtra(String name) => _first(_abilityExtraPhrases, name) ?? _first(_abilityExtraWords, name);
  static String? _extraWeapon(String name) => _first(_extraWeaponPhrases, name) ?? _first(_extraWeaponWords, name);

  /// Caminho do asset ou null (o chamador usa o ícone Material de hoje).
  static String? resolve({required ActionArtKind kind, required String name, String description = '', String category = ''}) {
    final file = resolveFile(kind: kind, name: name, description: description, category: category);
    return file == null ? null : path(file);
  }

  /// O arquivo escolhido (sem pasta nem extensão; 'skills/skill_aim' leva a
  /// subpasta) ou null. 2.14.0: o mesmo detector da silhueta da árvore.
  static String? resolveFile({required ActionArtKind kind, required String name, String description = '', String category = ''}) =>
      _resolveFile(kind, _normalize(name), _normalize(description), category);

  static String? _resolveFile(ActionArtKind kind, String name, String description, String category) {
    switch (kind) {
      case ActionArtKind.spell:
      case ActionArtKind.ability:
        // 1.3.85: habilidade que não é Magia usa a técnica como reserva.
        final abilityNotSpell = kind == ActionArtKind.ability && category != 'Magia';
        // 2.14.0: nome → categoria → descrição.
        final byName = _first(_newSpellPhrases, name) ??
            _first(kind == ActionArtKind.ability ? _abilityTermsForName : _spellTermsForName, name) ??
            _first(newSpellTerms, name) ??
            _first(weakNameTerms, name) ??
            _extraSpell(name) ??
            (abilityNotSpell ? _abilityExtra(name) : null) ??
            _first(ptNameTerms, name) ??
            (abilityNotSpell ? _first(ptAbilityTerms, name) : null);
        if (byName != null) return byName;
        if (category == 'Passiva') return 'ability_passive';
        if (category == 'Técnica') return 'ability_technique';
        return _first(_spellTermsForDescription, description) ??
            _first(_ptDescriptionTerms, description) ??
            (abilityNotSpell ? 'ability_technique' : 'spell_magic_generic');
      case ActionArtKind.weapon:
        return _weapon(name, description) ?? 'item_sword';
      case ActionArtKind.item:
        switch (category) {
          case 'Arma':
            return _weapon(name, description) ?? 'item_sword';
          case 'Armadura':
            return _has(name, shieldTerms) || (!_hasAny(name) && _has(description, shieldTerms)) ? 'spell_shield' : 'item_armor';
          case 'Consumível':
            return _first(consumableTerms, name) ?? 'item_potion';
          case 'Munição':
            return 'item_ammo';
          case 'Acessório':
            return 'item_accessory';
          case 'Ferramenta':
            return 'item_tool';
          default:
            return _otherItem(name, isName: true) ?? _otherItem(description, isName: false);
        }
    }
  }

  static String? _weapon(String name, String description) =>
      _first(weaponTerms, name) ?? _first(_weaponTermsForDescription, description) ?? _extraWeapon(name);

  static String? _otherItem(String text, {required bool isName}) {
    final weapon = _first(isName ? weaponTerms : _weaponTermsForDescription, text);
    if (weapon != null) return weapon;
    if (_has(text, shieldTerms)) return 'spell_shield';
    if (_has(text, armorTerms)) return 'item_armor';
    if (!isName) return _first(itemTerms, text);
    return _first(_extraItemPhrases, text) ??
        _first(itemTerms, text) ??
        _first(newItemTerms, text) ??
        _extraWeapon(text) ??
        _first(_extraItemWords, text);
  }

  // Nome "com conteúdo" (qualquer palavra-chave de armadura) decide antes da descrição.
  static bool _hasAny(String name) => _has(name, shieldTerms) || _has(name, armorTerms);

  static String? _first(List<(String, List<String>)> table, String text) {
    if (text.isEmpty) return null;
    for (final (file, terms) in table) {
      if (_has(text, terms)) return file;
    }
    return null;
  }

  /// Casa só no início de palavra (inclusive frases com espaço); os de
  /// [wholeWordTerms], só como palavra inteira.
  static bool _has(String text, List<String> terms) {
    for (final term in terms) {
      final whole = wholeWordTerms.contains(term);
      var index = text.indexOf(term);
      while (index >= 0) {
        final end = index + term.length;
        final startOk = index == 0 || !_isWordChar(text.codeUnitAt(index - 1));
        final endOk = !whole || end == text.length || !_isWordChar(text.codeUnitAt(end));
        if (startOk && endOk) return true;
        index = text.indexOf(term, index + 1);
      }
    }
    return false;
  }

  static bool _isWordChar(int c) => (c >= 0x61 && c <= 0x7A) || (c >= 0x30 && c <= 0x39);

  // Normalização: minúsculas, sem acentos/cedilha.
  static String _normalize(String value) {
    var text = value.trim().toLowerCase();
    const replacements = {
      'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
      'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i', 'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o',
      'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ç': 'c',
    };
    replacements.forEach((from, to) => text = text.replaceAll(from, to));
    return text;
  }
}

/// Tamanho da arte: 52 dp no modo normal e 44 dp no compacto.
double actionArtSize(bool compact) => abyssArtIconSize(compact);

/// Mostra a ilustração (design do Abissal, em todos os temas); sem arte, devolve exatamente [fallback], sem envolver
/// em nada.
class ActionIconSlot extends StatelessWidget {
  final String themeId;
  final String? artPath;
  final Widget fallback;

  /// Lado da arte; os chamadores passam [actionArtSize] (compacto ou não).
  final double size;

  const ActionIconSlot({super.key, required this.themeId, required this.artPath, required this.fallback, required this.size});

  @override
  Widget build(BuildContext context) {
    final art = artPath;
    if (art == null) return fallback;
    final ratio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
    return Image.asset(
      art,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
      cacheWidth: math.min(256, (size * ratio).ceil()),
      excludeFromSemantics: true,
      errorBuilder: (_, __, ___) => fallback,
    );
  }
}
