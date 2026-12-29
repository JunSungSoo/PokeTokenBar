'use strict';

const {candidates, estimatedSpeed} = require('./challenge-policy.cjs');
const {combinedBoosts} = require('./challenge-buffs.cjs');

const REVISION = 'ptb-challenge-post-red-v1';
const dances = new Set(['dragondance', 'quiverdance']);
const recovery = new Set(['recover', 'roost']);
const protection = new Set(['protect', 'detect']);
const screenCategory = {reflect: 'Physical', lightscreen: 'Special'};
const normalize = name => String(name).toLowerCase().replace(/[^a-z0-9]/g, '');
const typesOf = (dex, pokemon) => pokemon.visibleTypes ?? dex.species.get(pokemon.name).types;

function effectiveness(dex, type, types) {
  return dex.getImmunity(type, types) ? 2 ** dex.getEffectiveness(type, types) : 0;
}

function typeMatchup(dex, ownTypes, foeTypes) {
  const offense = Math.max(...ownTypes.map(type => effectiveness(dex, type, foeTypes)));
  const incoming = Math.max(...foeTypes.map(type => effectiveness(dex, type, ownTypes)));
  return offense - incoming;
}

function attackMultiplier(dex, id, type, foeTypes, foeAvoidsEarthquake) {
  if (id === 'earthquake' && (foeTypes.includes('Flying') || foeAvoidsEarthquake)) return 0;
  return effectiveness(dex, type, foeTypes);
}

function attackType(move, own, mega) {
  return move.id === 'return' && own.speciesID === 373 && (own.mega || mega) ? 'Flying' : move.type;
}

function switchPriority(dex, frame, action, foeTypes, context) {
  const incoming = frame.own[action.index - 1];
  const resources = frame.resources.find(member => member.id === incoming.id);
  const moves = incoming.moveIDs.map(id => dex.moves.get(id));
  const potentialMega = incoming.speciesID === 373 && incoming.item === 'salamencite';
  const coverage = moves.reduce((best, move, index) => {
    if (move.category === 'Status' || resources?.moves[index]?.pp === 0) return best;
    const multiplier = attackMultiplier(dex, move.id, attackType(move, incoming, potentialMega), foeTypes, context.foeAvoidsEarthquake);
    return Math.max(best, multiplier);
  }, 0);
  return {action, matchup: typeMatchup(dex, typesOf(dex, incoming), foeTypes), coverage};
}

function canStall(dex, frame, own, foe, attacks, context) {
  if (context.guardStreak) return false;
  const field = frame.field;
  const theirEffectExpires = field.foeSide.some(effect => effect.timing?.remaining === 1 &&
    (effect.id === 'tailwind' || attacks.some(attack => attack.multiplier > 0 &&
      attack.data.category === screenCategory[effect.id])));
  const foeSpeed = estimatedSpeed(dex, {species: foe.name, level: foe.level, status: foe.status, boosts: {spe: foe.speedStage}});
  return theirEffectExpires || (field.conditionTimings?.trickroom?.remaining === 1 && own.effectiveSpeed > foeSpeed);
}

function statStage(stages = 0) {
  return stages >= 0 ? (2 + stages) / 2 : 2 / (2 - stages);
}

function mayLoseThreeQuarters(dex, own, foe, foeTypes, context) {
  const ownTypes = context.ownTypes;
  const species = dex.species.get(foe.name);
  // An unrevealed opponent is assessed against strong same-type attacks and any exposed coverage.
  const threats = [...foeTypes.flatMap(type => ['Physical', 'Special'].map(category => ({type, category, basePower: 120}))),
    ...context.revealedMoves.map(name => dex.moves.get(name)).filter(move => move.category !== 'Status')];
  return threats.some(move => {
    const multiplier = effectiveness(dex, move.type, ownTypes);
    if (!multiplier) return false;
    if (typeof move.damage === 'number') return move.damage * 4 >= own.maxHP * 3;
    if (move.damage === 'level') return foe.level * 4 >= own.maxHP * 3;
    const physical = move.category === 'Physical';
    const offenseStat = physical ? 'atk' : 'spa', defenseStat = physical ? 'def' : 'spd';
    const offense = Math.floor(((2 * species.baseStats[offenseStat] + 94) * foe.level / 100 + 5) * 1.1) *
      statStage(context.foeBoosts[offenseStat]);
    const defense = own.stats[defenseStat] * statStage(own.boosts?.[defenseStat]);
    const hits = Array.isArray(move.multihit) ? move.multihit[1] : move.multihit || 1;
    const basePower = (move.basePower || 120) * hits;
    const stab = foeTypes.includes(move.type) ? 1.5 : 1;
    const damage = (((2 * foe.level / 5 + 2) * basePower * offense / defense) / 50 + 2) * stab * multiplier;
    return damage * 4 >= own.maxHP * 3;
  });
}

function mostDamage(attacks, own, ownTypes) {
  let best, bestScore = -Infinity;
  for (const attack of attacks) {
    const {data, type, multiplier} = attack;
    const stab = ownTypes.includes(type) ? (own.ability === 'Adaptability' ? 2 : 1.5) : 1;
    const stat = data.category === 'Physical' ? 'atk' : 'spa';
    const attackStat = own.stats[stat] * statStage(own.boosts?.[stat]);
    const burned = own.status === 'brn' && stat === 'atk';
    const aerilate = data.id === 'return' && type === 'Flying';
    const power = aerilate ? data.power * 1.2 : data.power;
    const accuracy = data.accuracy === true ? 1 : (data.accuracy ?? 100) / 100;
    const score = (power || 1) * multiplier * stab * attackStat * accuracy * (burned ? 0.5 : 1);
    if (score > bestScore) {
      best = attack;
      bestScore = score;
    }
  }
  return best?.action;
}

function chooseAction(dex, frame, context) {
  const slot = frame.slots[0], foe = frame.foe[0];
  const legal = candidates(frame).filter(action => action.kind !== 'switch' || slot.mustSwitch || !context.trapped);
  const own = frame.own.find(member => member.active);
  if (!legal.length) throw Error('No legal post-Red action');
  if (!foe || !own) return legal[0];
  const foeTypes = typesOf(dex, foe);
  const switches = legal.filter(action => action.kind === 'switch')
    .map(action => switchPriority(dex, frame, action, foeTypes, context))
    .sort((first, second) => Math.sign(second.matchup) - Math.sign(first.matchup) ||
      second.coverage - first.coverage || second.matchup - first.matchup);
  if (slot.mustSwitch) return switches[0]?.action ?? legal[0];

  const mega = own.speciesID === 373 && !!slot.canMegaEvo;
  const ownTypes = context.ownTypes;
  const matchup = typeMatchup(dex, ownTypes, foeTypes);
  if (!mega && context.foeAtSwitchThreshold && matchup < 0) {
    const betterSwitch = switches.find(candidate => candidate.matchup > matchup);
    if (betterSwitch) return betterSwitch.action;
  }
  const moves = legal.filter(action => action.kind === 'move').map(action => {
    const data = slot.moves.find(move => move.index === action.index);
    const id = dex.moves.get(data.apiName).id;
    const type = attackType({...data, id}, own, mega);
    return {action, data: {...data, id}, type, multiplier: attackMultiplier(dex, id, type, foeTypes, context.foeAvoidsEarthquake)};
  });
  const heal = moves.find(move => recovery.has(move.data.id));
  const guard = moves.find(move => protection.has(move.data.id));
  const danceId = own.speciesID === 130 ? 'dragondance' : own.speciesID === 637 ? 'quiverdance' : undefined;
  const dance = moves.find(move => move.data.id === danceId);
  const attacks = moves.filter(move => move.data.category !== 'Status' &&
    !(move.data.id === 'earthquake' && move.multiplier === 0) &&
    !(own.speciesID === 373 && move.data.id === 'return' && !own.mega && !mega));
  const primary = own.speciesID === 373 ? attacks.filter(move =>
    ['earthquake', 'return'].includes(move.data.id) && move.multiplier >= 1) : [];
  const attack = mostDamage(primary.length ? primary : attacks, own, ownTypes);
  const selected = (mega ? attack : undefined)
    ?? (own.hp * 5 < own.maxHP * 2 && context.consecutiveHeals < 2 ? heal?.action : undefined)
    ?? (guard && canStall(dex, frame, own, foe, attacks, context) ? guard.action : undefined)
    ?? (dance && own.hp * 4 >= own.maxHP * 3 && !context.danced && !context.reentry &&
      (matchup > 0 || !mayLoseThreeQuarters(dex, own, foe, foeTypes, context)) ? dance.action : undefined)
    ?? attack
    ?? switches[0]?.action
    // Encore and depleted PP can leave a battler without another legal action.
    ?? legal[0];
  return selected.kind === 'move' && mega ? {...selected, mega: true} : selected;
}

function history(log, ownLabel, foeLabel) {
  let danced = false, entries = 0, consecutiveHeals = 0;
  const revealedMoves = new Set();
  for (const line of log) {
    const [, event, actor, value] = line.split('|');
    if ((event === 'switch' || event === 'drag') && actor === ownLabel) {
      entries++;
      consecutiveHeals = 0;
    }
    if (event === 'cant' && actor === ownLabel) consecutiveHeals = 0;
    if (event !== 'move') continue;
    if (actor === foeLabel) revealedMoves.add(value);
    if (!actor?.startsWith('p2a:')) continue;
    const move = normalize(value);
    if (dances.has(move)) danced = true;
    if (actor === ownLabel) consecutiveHeals = recovery.has(move) ? consecutiveHeals + 1 : 0;
  }
  return {danced, reentry: entries > 1, consecutiveHeals, revealedMoves: [...revealedMoves]};
}

function context(battle, log) {
  const own = battle.p2.active[0], foe = battle.p1.active[0];
  if (!own || !foe) return {};
  return {...history(log, own.toString(), foe.toString()),
    guardStreak: !!own.volatiles.stall,
    ownTypes: own.getTypes(),
    trapped: !!own.trapped,
    foeAtSwitchThreshold: foe.hp * 100 >= foe.maxhp * 55,
    foeAvoidsEarthquake: foe.hasAbility('levitate') || foe.hasItem('airballoon'),
    foeBoosts: combinedBoosts(foe)};
}

module.exports = {REVISION, chooseAction, context};
