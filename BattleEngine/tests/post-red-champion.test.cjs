'use strict';

const {test} = require('node:test');
const assert = require('node:assert/strict');
const {OwnedBattle} = require('../engine.cjs');

const revision = 'ptb-challenge-post-red-v1';
const stats = {hp: 320, atk: 240, def: 210, spa: 240, spd: 210, spe: 250};
const ivs = Object.fromEntries(Object.keys(stats).map(stat => [stat, 31]));
const teamMember = (species, ability, moves, item) => ({
  id: species, species, ability, moves, item, level: 100, nature: 'Hardy', stats, ivs
});
const champion = [
  teamMember('Arceus-Fighting', 'Adaptability', ['recover', 'earthquake', 'thunderbolt', 'judgment'], 'expertbelt'),
  teamMember('Gyarados', 'Moxie', ['waterfall', 'protect', 'dragondance', 'icefang'], 'metronome'),
  teamMember('Garchomp', 'Rough Skin', ['dragonclaw', 'earthquake', 'protect', 'rockslide'], 'softsand'),
  teamMember('Volcarona', 'Flame Body', ['bugbuzz', 'protect', 'quiverdance', 'fierydance'], 'charcoal'),
  teamMember('Zapdos', 'Lightning Rod', ['detect', 'thunderbolt', 'voltswitch', 'roost'], 'magnet'),
  teamMember('Salamence', 'Intimidate', ['outrage', 'protect', 'earthquake', 'return'], 'salamencite')
];
const opponents = [
  teamMember('Raichu', 'Static', ['thunderbolt']),
  teamMember('Gengar', 'Levitate', ['shadowball']),
  teamMember('Skarmory', 'Sturdy', ['bravebird']),
  teamMember('Snorlax', 'Thick Fat', ['bodyslam']),
  teamMember('Tyranitar', 'Sand Stream', ['stoneedge']),
  teamMember('Blissey', 'Natural Cure', ['seismictoss']),
  teamMember('Tauros', 'Intimidate', ['doubleedge']),
  teamMember('Gothitelle', 'Shadow Tag', ['psychic'])
];
function match(lead, target, {mode = 'singles', automaticOpponent = true, challengeBoosts} = {}) {
  const leadFirst = (team, species) => [...team.filter(member => member.species === species),
    ...team.filter(member => member.species !== species)];
  const engine = new OwnedBattle(mode, [leadFirst(opponents, target).slice(0, 6), leadFirst(champion, lead)], [1, 2, 3, 4],
    {profile: 'challenge', automaticOpponent, expectedPolicyRevision: revision, challengeBoosts});
  return {engine, own: engine.battle.p2.active[0], foe: engine.battle.p1.active[0]};
}
const act = ({engine}) => {
  engine.runCPU();
  return engine.battle.p2.choice.actions[0];
};
const setHealth = (pokemon, hp) => { pokemon.hp = hp; };

// Real requests exercise the opted-in policy while the human side is still choosing.
test('switches at exactly 55 percent to the better typing, then keeps its own attack below the threshold', () => {
  const risky = match('Gyarados', 'Raichu');
  setHealth(risky.foe, 176);
  const choice = act(risky);
  assert.equal(choice.choice, 'switch');
  assert.equal(choice.target.species.name, 'Garchomp');
  const belowThreshold = match('Gyarados', 'Raichu');
  setHealth(belowThreshold.foe, 175);
  assert.equal(act(belowThreshold).moveid, 'waterfall');
});

test('uses available super-effective coverage to break a tie between better typings', () => {
  const battle = match('Volcarona', 'Tyranitar');
  const arceus = battle.own.side.pokemon.find(member => member.species.num === 493);
  arceus.moveSlots.find(move => move.id === 'earthquake').pp = 0;
  const choice = act(battle);
  assert.equal(choice.choice, 'switch');
  assert.equal(choice.target.species.name, 'Garchomp');
});

test('switches to a less exposed living teammate when no favourable typing remains', () => {
  const battle = match('Gyarados', 'Raichu');
  for (const member of battle.own.side.pokemon.filter(member => ![130, 145].includes(member.species.num))) {
    member.hp = 0;
    member.fainted = true;
  }
  const choice = act(battle);
  assert.equal(choice.choice, 'switch');
  assert.equal(choice.target.species.name, 'Zapdos');
});

test('attacks instead of submitting an illegal switch against Shadow Tag', () => {
  const battle = match('Arceus-Fighting', 'Gothitelle');
  assert.equal(act(battle).choice, 'move');
});

test('mega evolves Salamence and scores Return with its new Flying type', () => {
  for (const target of ['Gengar', 'Skarmory']) {
    const battle = match('Salamence', target);
    const action = act(battle);
    assert.equal(action.mega, true);
    assert.equal(action.moveid, 'return');
  }
  const fallback = match('Salamence', 'Raichu');
  assert.equal(act(fallback).moveid, 'earthquake');
  const finishingTailwind = match('Salamence', 'Gengar');
  finishingTailwind.foe.side.addSideCondition('tailwind', finishingTailwind.foe);
  finishingTailwind.foe.side.sideConditions.tailwind.duration = 1;
  const action = act(finishingTailwind);
  assert.equal(action.moveid, 'return');
  assert.equal(action.mega, true);
});

test('uses Outrage only when Earthquake and Flying Return are ineffective', () => {
  const battle = match('Salamence', 'Raichu');
  const foe = battle.foe;
  // An airborne Electric opponent resists Flying and ignores Ground.
  foe.setType(['Electric', 'Flying']);
  assert.equal(act(battle).moveid, 'outrage');
  const floating = match('Salamence', 'Raichu');
  floating.foe.setItem('airballoon');
  assert.equal(act(floating).moveid, 'outrage');
});

test('uses Protect or Detect only to expire a relevant timed effect', () => {
  assert.notEqual(act(match('Garchomp', 'Blissey')).moveid, 'protect');
  const tailwind = match('Garchomp', 'Blissey');
  tailwind.foe.side.addSideCondition('tailwind', tailwind.foe);
  assert.notEqual(act(tailwind).moveid, 'protect');
  const ending = match('Garchomp', 'Blissey');
  ending.foe.side.addSideCondition('tailwind', ending.foe);
  ending.foe.side.sideConditions.tailwind.duration = 1;
  assert.equal(act(ending).moveid, 'protect');
  const trickRoom = match('Zapdos', 'Blissey');
  trickRoom.engine.battle.field.addPseudoWeather('trickroom', trickRoom.foe);
  trickRoom.engine.battle.field.pseudoWeather.trickroom.duration = 1;
  assert.equal(act(trickRoom).moveid, 'detect');
  for (const screen of ['reflect', 'lightscreen']) {
    const screened = match('Volcarona', 'Blissey');
    screened.foe.side.addSideCondition(screen, screened.foe);
    screened.foe.side.sideConditions[screen].duration = 1;
    assert.equal(act(screened).moveid === 'protect', screen === 'lightscreen');
  }
});

test('uses one dance across the team at 75 percent and skips it on re-entry', () => {
  const safe = match('Gyarados', 'Blissey');
  setHealth(safe.own, 240);
  assert.equal(act(safe).moveid, 'dragondance');
  const below = match('Gyarados', 'Blissey');
  setHealth(below.own, 239);
  assert.notEqual(act(below).moveid, 'dragondance');
  const reentry = match('Gyarados', 'Blissey');
  reentry.engine.battle.add('switch', reentry.own, 'Gyarados', '100/100');
  assert.notEqual(act(reentry).moveid, 'dragondance');
  const shared = match('Volcarona', 'Blissey');
  assert.equal(act(match('Volcarona', 'Blissey')).moveid, 'quiverdance');
  shared.engine.battle.addMove('move', 'p2a: Gyarados', 'Dragon Dance', 'p2a: Gyarados');
  assert.notEqual(act(shared).moveid, 'quiverdance');
});

test('withholds dance if an unfavourable foe can take 75 percent with one attack', () => {
  const danger = match('Gyarados', 'Raichu');
  setHealth(danger.foe, 175);
  assert.notEqual(act(danger).moveid, 'dragondance');
  const boosted = match('Gyarados', 'Tauros', {challengeBoosts: {atk: 2}});
  assert.notEqual(act(boosted).moveid, 'dragondance');
});

test('recovers below 40 percent but never uses a third consecutive recovery', () => {
  const exact = match('Arceus-Fighting', 'Snorlax');
  setHealth(exact.own, 128);
  assert.notEqual(act(exact).moveid, 'recover');
  const below = match('Arceus-Fighting', 'Snorlax');
  setHealth(below.own, 127);
  assert.equal(act(below).moveid, 'recover');
  const repeated = match('Zapdos', 'Blissey');
  setHealth(repeated.own, 127);
  for (const turn of [1, 2]) {
    repeated.engine.battle.addMove('move', repeated.own, 'Roost', repeated.own);
    repeated.engine.battle.add('turn', turn + 1);
  }
  assert.notEqual(act(repeated).moveid, 'roost');
});

test('requires opt-in to an automated singles challenge and uses deterministic choices', () => {
  assert.throws(() => match('Salamence', 'Gengar', {mode: 'doubles'}), /singles/);
  assert.throws(() => match('Salamence', 'Gengar', {automaticOpponent: false}), /singles/);
  const battle = match('Salamence', 'Gengar');
  const seed = battle.engine.battle.prng.getSeed();
  act(battle);
  assert.equal(battle.engine.battle.prng.getSeed(), seed);
});
