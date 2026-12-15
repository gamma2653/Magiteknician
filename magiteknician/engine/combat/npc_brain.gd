class_name NpcBrain
extends RefCounted
## Decides which spell an NPC reaches for next.
##
## Each spell the NPC can afford is given a weight for the situation, and
## one is drawn at random in proportion. The weights make the NPC sensible;
## the draw keeps it from being predictable.

const ATTACK_BASE_WEIGHT := 1.0
## Damage that doubles an attack's weight.
const ATTACK_REFERENCE_DAMAGE := 20.0
## An attack is worth this much less against a foe who is warded.
const ATTACK_INTO_WARD_FACTOR := 0.6
const WARD_IDLE_WEIGHT := 0.25
const WARD_THREAT_WEIGHT := 5.0
const HEAL_URGENT_WEIGHT := 6.0
const HEAL_IDLE_WEIGHT := 0.15
## Weight of battering a ward that the blow would use up entirely.
const BATTER_WEIGHT := 3.5
## Weight of breaking a cast, before the harm the cast would do is added.
const INTERRUPT_WEIGHT := 2.0
const CHILL_WEIGHT := 1.2
const REFLECT_WEIGHT := 0.8
## An echo is worth this much of what the spell it would echo is worth.
const ECHO_FACTOR := 0.85
## Weight of taking a ward that is a whole attack's worth stronger.
const EXCHANGE_WEIGHT := 3.0


## The spell `me` should cast against `foe`, or null if there is nothing it
## can afford. `foe_spell` is the spell the foe is part-way through casting,
## if the NPC can see one.
static func choose(
	me: Duelist,
	foe: Duelist,
	foe_spell: Spell,
	profile: CasterProfile,
	rng: RandomNumberGenerator
) -> Spell:
	var candidates: Array[Spell] = []
	var weights: Array[float] = []
	var total := 0.0
	for spell in me.spellbook.spells:
		if spell == null or not me.can_afford(spell):
			continue
		var weight := weigh(spell, me, foe, foe_spell, profile)
		if weight <= 0.0:
			continue
		candidates.append(spell)
		weights.append(weight)
		total += weight
	if candidates.is_empty():
		return null
	var draw := rng.randf() * total
	for i in candidates.size():
		draw -= weights[i]
		if draw <= 0.0:
			return candidates[i]
	return candidates[-1]


## How much `me` wants to cast `spell` just now. Zero means not at all.
## `share` is how much of its strength the spell would have, which is less
## than all of it when it is an echo that would cast it. It decides whether
## a ward would be wasted and how much of the foe's an exchange would keep,
## and nothing else.
static func weigh(spell: Spell, me: Duelist, foe: Duelist, foe_spell: Spell, profile: CasterProfile, share: float = 1.0) -> float:
	var threat := threat_of(foe_spell, me)
	var weight := 0.0
	for effect in spell.effects:
		if effect == null:
			continue
		match effect.kind:
			SpellEffect.Kind.DAMAGE:
				var attack := ATTACK_BASE_WEIGHT + effect.amount / ATTACK_REFERENCE_DAMAGE
				if foe.is_warded():
					attack *= ATTACK_INTO_WARD_FACTOR
				weight += attack
			SpellEffect.Kind.WARD:
				if me.ward >= effect.amount * share:
					continue
				if threat > 0.0:
					weight += WARD_THREAT_WEIGHT * profile.caution * (threat / ATTACK_REFERENCE_DAMAGE)
				else:
					weight += WARD_IDLE_WEIGHT * profile.caution
			SpellEffect.Kind.HEAL:
				var health_share := me.health / me.max_health
				if health_share < profile.heal_below:
					weight += HEAL_URGENT_WEIGHT * (1.0 - health_share)
				elif me.health < me.max_health - effect.amount:
					weight += HEAL_IDLE_WEIGHT
			SpellEffect.Kind.BATTER:
				if foe.is_warded():
					weight += BATTER_WEIGHT * minf(foe.ward / effect.amount, 1.0)
			SpellEffect.Kind.INTERRUPT:
				# There has to be a cast to break and no ward to keep the
				# interruption out.
				if foe_spell != null and not foe.is_warded():
					weight += INTERRUPT_WEIGHT + threat / ATTACK_REFERENCE_DAMAGE
			SpellEffect.Kind.CHILL:
				if not foe.is_chilled():
					weight += CHILL_WEIGHT
			SpellEffect.Kind.REFLECT:
				# It goes with the ward it is raised with, and is wasted with
				# it: it would not change what the ward already up turns back.
				if threat > 0.0 and me.ward_reflect <= 0.0 and not _ward_is_wasted(spell, me, share):
					weight += REFLECT_WEIGHT * profile.caution
			SpellEffect.Kind.ECHO:
				# It is worth what the spell it would cast is worth, and
				# an echo of an echo is worth nothing.
				if foe.last_spell != null and not _echoes(foe.last_spell):
					weight += ECHO_FACTOR * effect.amount * weigh(foe.last_spell, me, foe, foe_spell, profile, effect.amount)
			SpellEffect.Kind.TRANSMUTE:
				# A ward is for a blow that is coming. With none coming,
				# and health to win back, it is worth more as health.
				var health_share := me.health / me.max_health
				if me.is_warded() and threat <= 0.0 and health_share < profile.heal_below:
					weight += HEAL_URGENT_WEIGHT * (1.0 - health_share) * minf(me.ward / effect.amount, 1.0)
			SpellEffect.Kind.EXCHANGE:
				# What the caster would keep of the foe's ward, for the whole of
				# their own.
				var kept := foe.ward * clampf(effect.amount * share, 0.0, 1.0)
				if kept > me.ward:
					weight += EXCHANGE_WEIGHT * minf((kept - me.ward) / ATTACK_REFERENCE_DAMAGE, 1.0)
	return weight


## True if a ward `spell` raises, at `share` of its strength, would be
## wasted on the one `me` has. As when the ward itself is weighed, one as
## strong is reason enough not to raise another.
static func _ward_is_wasted(spell: Spell, me: Duelist, share: float) -> bool:
	for effect in spell.effects:
		if effect != null and effect.kind == SpellEffect.Kind.WARD and me.ward >= effect.amount * share:
			return true
	return false


static func _echoes(spell: Spell) -> bool:
	for effect in spell.effects:
		if effect != null and effect.kind == SpellEffect.Kind.ECHO:
			return true
	return false


## The damage `spell` would do to `target`, cast at them just now at full
## potency. It is what damage_of() says, and for an echo what it would cast
## again: the last spell of the target's own, at the echo's share of it.
static func threat_of(spell: Spell, target: Duelist) -> float:
	var threat := damage_of(spell)
	if spell == null or target.last_spell == null:
		return threat
	for effect in spell.effects:
		if effect != null and effect.kind == SpellEffect.Kind.ECHO:
			threat += clampf(effect.amount, 0.0, 1.0) * damage_of(target.last_spell)
	return threat


## The damage `spell` would do by itself at full potency. Zero for no spell,
## and for an echo, which does none of its own.
static func damage_of(spell: Spell) -> float:
	if spell == null:
		return 0.0
	var damage := 0.0
	for effect in spell.effects:
		if effect != null and effect.kind == SpellEffect.Kind.DAMAGE:
			damage += effect.amount
	return damage
