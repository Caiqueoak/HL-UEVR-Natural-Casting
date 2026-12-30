"""Check the Studio's reference motions and data generation against the shipped rules."""
import contextlib
import dataclasses
import io
import json
import math
import os
from pathlib import Path
import random
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest import mock

STUDIO = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(STUDIO / "generator"))
import attempts
import generate
import guides
import listen
import live
import references
import selection


def quietly(run, *args, **options):
    with contextlib.redirect_stdout(io.StringIO()) as output:
        result = run(*args, **options)
    return result, [json.loads(line) for line in output.getvalue().splitlines()]


HEAD = dict(location=generate.HEAD, direction=(1, 0, 0))


def turned(vector, yaw, pitch):
    x, y, z = vector
    x, z = x * math.cos(pitch) - z * math.sin(pitch), x * math.sin(pitch) + z * math.cos(pitch)
    return x * math.cos(yaw) - y * math.sin(yaw), x * math.sin(yaw) + y * math.cos(yaw), z


def drawn_loosely(gesture, chance):
    """The frames of a gesture as a careless player draws it: turned, tilted, larger, faster and with the wrist off."""
    def within(degrees):
        return math.radians(chance.uniform(-degrees, degrees))
    turn, wrist = (within(20), within(15)), (within(15), within(12))
    size, tempo = chance.uniform(0.75, 1.4), chance.uniform(0.6, 1.6)
    frames = generate.build_frames(gesture, references.OFF_REST)
    begin = next((f for f in frames if f["inputs"].get("wandTrigger") or f["inputs"].get("wandGrip")), frames[0])

    def bent(frame, hand):
        origin, pose = begin[hand]["location"], frame[hand]
        moved = turned([size * (a - b) for a, b in zip(pose["location"], origin)], *turn)
        result = dict(pose, location=[a + b for a, b in zip(origin, moved)],
                      **{axis: turned(pose[axis], *wrist) for axis in ("direction", "right")})
        if "grip" in pose:
            result["grip"] = {axis: turned(vector, *wrist) for axis, vector in pose["grip"].items()}
        return result
    drawn = [dict(dt=1 / generate.RATE / tempo, head=HEAD, tracked=True, inputs=f["inputs"],
                  right=bent(f, "wand"), left=bent(f, "off")) for f in frames]
    return [dict(drawn[0], inputs={})] * 20 + drawn  # the hands are there before a button is pressed


def outputs(events):
    return [event["cast"] for event in events if "cast" in event]


class StudioTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.recognizer = generate.Recognizer()
        cls.gestures = references.references(cls.recognizer.catalog)

    @unittest.skipUnless(sys.platform == "win32", "The voice recognizer is a Windows library")
    def test_the_microphone_session_answers_with_the_games_spell_names(self):
        said = mock.Mock(hear=lambda sound: ["AvadaKedavra", "Accio"] if sound == b"word" else [])
        lines = [json.dumps(line) for line in ({}, {"sound": "d29yZA=="}, {"sound": ""}, {})]
        with mock.patch.object(listen.voice, "Vosk"), mock.patch.object(listen.voice, "Listener", return_value=said), \
                mock.patch.object(sys, "stdin", lines):
            _, events = quietly(listen.main)
        self.assertEqual(events, [dict(ready=True), dict(spell="Spell_Avadakedavra"), dict(spell="Spell_Accio"), dict(ready=True)])
        said.close.assert_called_once()

    def test_every_catalog_action_has_a_reference(self):
        catalog = self.recognizer.catalog
        names = {g.id.split("/")[1] for g in self.gestures}
        features = {"wristTwist", "roomDismiss", "offhand"}  # shared rule parts, not spells
        self.assertEqual(set(catalog["individual"]["spells"]) - features - names, set())
        self.assertEqual(set(catalog["shared"]["cooldowns"]) - names, set())

    def test_references_cast_only_their_spell(self):
        with TemporaryDirectory() as folder:
            index, events = quietly(generate.generate, False, Path(folder))
            self.assertEqual([g["id"] for g in index["gestures"] if not g["passed"]], [])
            self.assertEqual(len(index["gestures"]), len(self.gestures))
            self.assertEqual([g["id"] for g in index["guides"] if not g["passed"]], [])
            self.assertEqual(events[-1]["stage"], "published")

    def test_everything_done_with_the_hands_has_a_path_and_words(self):
        content = json.loads(selection.CONTROLS.read_text(encoding="utf-8"))
        shown = {guide.id for guide in guides.guides(self.recognizer.catalog)}
        by_hand = {"command/" + c["id"] for c in content["controls"] if "sends" in c and c["inputs"][0]["at"] not in ("button", "stick")}
        self.assertEqual({name for name in shown if name.startswith("command/")}, by_hand)
        self.assertEqual({name for name in shown if name.startswith("ride/")}, set(content["rides"]))

    def test_a_riding_guide_that_does_not_reach_its_goal_is_noticed(self):
        known = {guide.id: guide for guide in guides.guides(self.recognizer.catalog)}
        climb = known["ride/climb"]
        self.assertTrue(generate.guide_works(self.recognizer, climb, known, references.OFF_REST))
        still = dataclasses.replace(climb, wand=climb.wand[:1], off=climb.off[:1])
        self.assertFalse(generate.guide_works(self.recognizer, still, known, references.OFF_REST))

    def test_spells_follow_each_other_with_a_new_press(self):
        """Every ordered pair, the second starting where the first ended. Gestures at the head cannot be moved."""
        chained = [g for g in self.gestures if not g.context and g.inputs == references.held()
                   and g.group in ("Directional", "Shaped") and g.id not in ("natural/lumos", "natural/Spell_Disillusionment")]
        self.assertGreater(len(chained), 10)
        failed = [f"{a.title} > {b.title}: {outputs}" for a in chained for b in chained
                  if (outputs := self.chain(a, b)) != [a.expected, b.expected]]
        self.assertEqual(failed, [])
        same_press = self.chain(chained[0], chained[1], open_between=False)
        self.assertEqual(same_press, [chained[0].expected])

    def chain(self, first, second, open_between=True):
        end, start = first.wand[-1].pose, second.wand[0].pose
        offset = {c: end[c] - start[c] for c in "xyz"}
        begin = first.span[1] + 0.35
        moved = [references.Key(k.time + begin, {**k.pose, **{c: k.pose[c] + offset[c] for c in "xyz"}}, k.stop) for k in second.wand]
        trigger, last = dict(wandTrigger=True), begin + second.span[1]
        presses = [(0, first.span[1] + 0.05, trigger), (begin - 0.1, last + 1, trigger)] if open_between else references.held()
        both = references.Gesture("chain", "", "", "", "", "", wand=[*first.wand, *moved], inputs=presses, span=(0, last))
        frames = generate.build_frames(both, references.OFF_REST)
        return [o["output"] for o in self.recognizer.play(both, frames)]

    def test_shown_frames_are_the_validated_frames(self):
        gesture = next(g for g in self.gestures if g.id == "natural/Spell_Depulso")
        shown = json.loads(json.dumps(generate.describe(self.recognizer, gesture, references.OFF_REST)))
        clip = shown["clips"]["right"]
        frames = [{**f, "wand": f["wand"], "off": f["off"]} for f in clip["frames"]]
        self.assertEqual(self.recognizer.play(gesture, frames), clip["casts"])

    def test_the_shown_motion_ends_in_the_final_pose(self):
        for gesture in self.gestures:
            last = generate.build_frames(gesture, references.OFF_REST)[-1]
            self.assertEqual(last["wand"], generate.controller(gesture.wand[-1].pose, True), gesture.id)

    def test_live_frames_cast_like_the_reference(self):
        for gesture in self.gestures:
            for right_handed in (True, False):
                frames = generate.build_frames(gesture, references.OFF_REST, right_handed=right_handed)
                wand, off = ("right", "left") if right_handed else ("left", "right")
                session = live.Session(self.recognizer, dict(context=gesture.context, rightHanded=right_handed))
                head = dict(location=generate.HEAD, direction=(1, 0, 0))
                casts = [e["cast"] for f in frames for e in session.step(json.loads(json.dumps(
                    dict(dt=1 / generate.RATE, head=head, tracked=True, inputs=f["inputs"], **{wand: f["wand"], off: f["off"]}))))
                    if "cast" in e]
                self.assertTrue(generate.casts_itself(gesture, casts), f"{gesture.id}: {casts}")

    def test_a_gesture_drawn_loosely_never_becomes_another(self):
        chance, others = random.Random(1), []
        for gesture in self.gestures:
            for _ in range(15):
                session = live.Session(self.recognizer, dict(context=gesture.context, rightHanded=True))
                casts = [cast for frame in drawn_loosely(gesture, chance) for cast in outputs(session.step(frame))]
                if casts and not generate.casts_itself(gesture, casts):
                    others.append(f"{gesture.id}: {casts}")
        self.assertEqual(others, [])

    def test_a_short_stop_is_enough_for_arresto(self):
        """The player raises the wand, stops for only 0.12 s and lets go."""
        gesture = next(g for g in self.gestures if g.id == "natural/Spell_ArrestoMomentum")
        frames = generate.build_frames(gesture, references.OFF_REST)
        highest = max(f["wand"]["location"][2] for f in frames)
        there = next(i for i, f in enumerate(frames) if highest - f["wand"]["location"][2] < 0.3)
        head = dict(location=generate.HEAD, direction=(1, 0, 0))
        session = live.Session(self.recognizer, dict(context={}, rightHanded=True))
        casts = []
        for frame in frames[:there + round(0.12 * generate.RATE)] + [dict(frames[there], inputs={})] * 40:
            casts += outputs(session.step(dict(dt=1 / generate.RATE, head=head, tracked=True, inputs=frame["inputs"], right=frame["wand"], left=frame["off"])))
        self.assertEqual(casts, ["spell:Spell_ArrestoMomentum"])

    def test_live_strokes_that_cast_nothing_are_explained(self):
        session = live.Session(self.recognizer, dict(context={}, rightHanded=True))
        events = []
        for i in range(120):
            pose = dict(references.WAND_REST, x=33 + min(4, max(0, i - 40)))
            events += session.step(dict(dt=1 / 72, head=dict(location=generate.HEAD, direction=(1, 0, 0)), tracked=True,
                                        inputs=dict(wandTrigger=30 < i < 90), right=generate.controller(pose, True),
                                        left=generate.controller(references.OFF_REST, False)))
        self.assertTrue(events)
        self.assertTrue(all("miss" in e for e in events), events)

    def body_session(self, right_handed=True):
        """Moves one hand to a place relative to the head and returns the events."""
        session = live.Session(self.recognizer, dict(context={}, rightHanded=right_handed))

        def hold(hand, place, grip=False, seconds=0.5, **more):
            rest = {"right": (30, 20, -30), "left": (30, -20, -30), hand: place}
            wand = "right" if right_handed else "left"
            events = []
            for _ in range(int(seconds * 72)):
                poses = {name: dict(location=[generate.HEAD[i] + p[i] for i in range(3)], direction=(1, 0, 0), right=(0, 1, 0)) for name, p in rest.items()}
                inputs = dict(wandTrigger=False, wandGrip=grip and hand == wand, offGrip=grip and hand != wand)
                events += session.step(dict(dt=1 / 72, head=dict(location=generate.HEAD, direction=(1, 0, 0)), tracked=True, inputs=inputs, **poses, **more))
            return events
        return hold

    def test_the_simulator_uses_the_places_on_the_body_of_the_mod(self):
        hold = self.body_session()
        self.assertEqual([e for e in hold("right", (30, 20, -30)) if e.get("inside")], [])
        self.assertEqual(hold("right", (-8, 24, -70))[-1]["inside"], ["wand"])
        self.assertEqual(hold("left", (-8, -24, -70))[-1]["inside"], ["book"])
        self.assertEqual(hold("left", (2, -12, -31))[-1]["inside"], ["heal"])
        self.assertEqual(hold("left", (2, 12, -31))[-1]["inside"], ["selected"])
        self.assertEqual(self.body_session(False)("left", (-8, -24, -70))[-1]["inside"], ["wand"])
        self.assertEqual(hold("left", (2, 3, -31))[-1]["inside"], ["heal"], "just past the middle")
        self.assertEqual(set(self.recognizer.zones()), {"waist", "chest", "item", "legs", "getoff"})

    def test_a_stowed_wand_casts_nothing(self):
        gesture = next(g for g in self.gestures if g.id == "natural/Spell_Depulso")
        frames = generate.build_frames(gesture, references.OFF_REST)
        for stowed in (True, False):
            session = live.Session(self.recognizer, dict(context={}, rightHanded=True))
            if stowed:
                hip = lambda grip: self.still(session, right=(-8, 24, -70), wandGrip=grip)
                self.assertEqual(outputs(hip(False) + hip(True) + hip(False)), ["body:stow"])
            casts = [e["cast"] for f in frames for e in session.step(dict(dt=1 / 72, head=HEAD, tracked=True, inputs=f["inputs"], right=f["wand"], left=f["off"]))
                     if "cast" in e]
            # Without the wand the game keeps its trigger.
            self.assertEqual(casts, [] if stowed else ["spell:Spell_Depulso"])

    def test_the_simulator_rides_with_the_rules_of_the_mod(self):
        """A creature called by voice, ridden by the reins and left by voice."""
        session = live.Session(self.recognizer, dict(context={}, rightHanded=True))
        rides = lambda events: [e["ride"] for e in events if "ride" in e]
        session.say("Spell_UpHippogriff")
        first = self.still(session)
        self.assertIn("spell:Spell_UpHippogriff", outputs(first))
        self.assertEqual(rides(first)[-1], dict(mount="hippogriff", flying=False, height=0, forward=0, turn=0, climb=0,
                                                boost=False, coasting=False, held=0, pace=0, lean=0))
        both = dict(wandGrip=True, offGrip=True)
        self.assertEqual(rides(self.still(session, **both))[-1]["held"], 2)
        beaten = rides(self.still(session, right=(30, 20, -50), left=(30, -20, -50), **both))[-1]
        self.assertEqual((beaten["pace"], beaten["forward"]), (1, 14745 / 32767), "a beat of the reins walks")
        self.still(session, **both)
        risen = rides(self.still(session, 1, right=(30, 20, 0), left=(30, -20, 0), **both))[-1]
        self.assertTrue(risen["flying"], "raised reins take off")
        self.assertGreater(risen["height"], 3, "and climb while raised")
        self.assertEqual(rides(self.still(session))[-1]["forward"], 14745 / 32767, "let go, it keeps its pace")
        session.say("Spell_Finite")
        left = self.still(session)
        self.assertIn("button:B", outputs(left))
        self.assertIs(rides(left)[-1], False)

    def test_a_debug_step_starts_on_its_mount(self):
        for mount in ("broom", "hippogriff", "graphorn"):
            session = live.Session(self.recognizer, dict(context={}, rightHanded=True, mount=mount))
            ride = [e["ride"] for e in self.still(session) if "ride" in e][-1]
            self.assertEqual((ride["mount"], ride["flying"], ride["pace"]), (mount, mount == "broom", 0))

    def test_either_hand_gets_off_the_broom_on_the_ground_and_holds_it(self):
        for hand, out in (("left", -34), ("right", 34)):
            session = live.Session(self.recognizer, dict(context={}, rightHanded=True, mount="broom"))
            events = self.get_off(session, hand, out)
            self.assertIs([e["ride"] for e in events if "ride" in e][-1], False, hand)
            self.assertIn("button:B", outputs(events), hand)
            self.assertIsNotNone([e["broom"] for e in events if "broom" in e][-1], hand)

    def test_high_above_the_ground_nothing_gets_off_the_broom(self):
        session = live.Session(self.recognizer, dict(context={}, rightHanded=True, mount="broom"))
        both = dict(wandGrip=True, offGrip=True)
        self.still(session, **both)
        risen = self.still(session, 4, right=(30, 20, 5), left=(30, -20, 5), **both)
        self.assertGreater([e["ride"] for e in risen if "ride" in e][-1]["height"], 1.8)
        events = self.get_off(session, "left", -34)
        self.assertNotIn("button:B", outputs(events))

    def test_low_hands_fly_the_broom_and_it_goes_on_without_them(self):
        """The hands take hold where the player does it, low; the free trigger boosts and the stick does not steer."""
        low = dict(left=(18, -5, -65), right=(16, 12, -60))
        both = dict(wandGrip=True, offGrip=True)
        for trigger, boosts in (("offTrigger", True), ("wandTrigger", False)):
            session = live.Session(self.recognizer, dict(context={}, rightHanded=True, mount="broom"))
            last = lambda events: [e["ride"] for e in events if "ride" in e][-1]
            self.still(session, **low, **both)
            pushed = last(self.still(session, **low, **both, leftStick=[1, 1]))
            self.assertEqual((pushed["forward"], pushed["turn"]), (1, 0))
            turning = last(self.still(session, left=(18, 15, -65), right=(16, 32, -60), **both))
            self.assertEqual((turning["forward"], turning["turn"], turning["boost"]), (1, 1, False))
            resting = last(self.still(session, 1))
            self.assertEqual((resting["forward"], resting["turn"], resting["coasting"]), (1, 0, True))
            events = self.still(session, **{trigger: 1})
            self.assertEqual(last(events)["boost"] if events else False, boosts, trigger)
            self.assertFalse({"button:RT", "button:LT", "body:wheel"} & set(outputs(events)), trigger)

    def test_a_mounted_player_casts_what_the_game_allows_with_the_free_wand_hand(self):
        known = {gesture.id: gesture for gesture in self.gestures}
        sends = {"natural/" + c["id"]: c["mounted"] for c in selection.read_controls() if "mounted" in c}
        self.assertEqual(sends, {"natural/revelio": ["button:LEFT"], "natural/compass": ["button:UP"]})
        for mount in ("broom", "graphorn", "hippogriff"):
            for name in (*sends, "natural/Spell_Depulso", "natural/basic"):
                session = live.Session(self.recognizer, dict(context={}, rightHanded=True, mount=mount))
                self.assertEqual(outputs(self.perform(session, known[name], offGrip=True)), sends.get(name, []), (mount, name))

    def test_by_the_controller_the_game_gets_the_sticks_and_nothing_goes_on(self):
        both = dict(wandGrip=True, offGrip=True)
        for mount in ("broom", "graphorn"):
            session = live.Session(self.recognizer, dict(context={}, rightHanded=True, mount=mount, rideGestures=False))
            last = lambda events: [e["ride"] for e in events if "ride" in e][-1]
            steered = last(self.still(session, leftStick=[1, 1], rightStick=[0, 1], **both))
            self.assertEqual((steered["forward"], steered["turn"], steered["climb"], steered["held"]), (1, 1, 1, 0))
            released = last(self.still(session))
            self.assertEqual((released["forward"], released["coasting"]), (0, False))
            self.assertIs(last(self.still(session, b=True)), False)

    def test_a_hand_between_the_legs_gets_off_a_creature_that_stands(self):
        recorded = (("left", (28, 0, -64), -34), ("left", (28, 15, -67), -34), ("right", (25, 20, -70), 54), ("right", (36, 13, -65), 47))
        for hand, legs, out in (("left", (5, 0, -75), -34), ("right", (5, 0, -75), 34), *recorded):
            session = live.Session(self.recognizer, dict(context={}, rightHanded=True, mount="graphorn"))
            events = self.get_off(session, hand, out, legs)
            self.assertIs([e["ride"] for e in events if "ride" in e][-1], False, (hand, legs))

    def test_leaning_does_not_move_a_creature(self):
        session = live.Session(self.recognizer, dict(context={}, rightHanded=True, mount="graphorn"))
        both = dict(wandGrip=True, offGrip=True)
        self.still(session, **both)
        ahead = dict(HEAD, location=[HEAD["location"][0] + 25, *HEAD["location"][1:]])
        rides = [e["ride"] for e in self.still(session, head=ahead, **both) if "ride" in e]
        self.assertEqual({(r["forward"], r["pace"]) for r in rides} - {(0, 0)}, set())

    def get_off(self, session, hand, out, legs=(5, 0, -75)):
        """Both hands let go, then one takes hold between the legs and pulls to its side."""
        reins = (24, 8, -62)
        grip = "offGrip" if hand == "left" else "wandGrip"
        frames = lambda place, seconds, **held: self.still(session, seconds, **{"left": reins, "right": reins, hand: place}, **held)
        return [*frames(reins, 0.3, wandGrip=True, offGrip=True), *frames(legs, 0.3),
                *frames(legs, 0.3, **{grip: True}), *frames((legs[0], out, legs[2]), 0.6, **{grip: True})]

    def still(self, session, seconds=0.4, right=(30, 20, -30), left=(30, -20, -30), head=HEAD, **inputs):
        """Both hands rest at these places from the head while the given buttons are held."""
        place = lambda p: dict(location=[generate.HEAD[i] + p[i] for i in range(3)], direction=(1, 0, 0), right=(0, 1, 0))
        frame = dict(dt=1 / 72, head=head, tracked=True, right=place(right), left=place(left),
                     inputs=dict(wandTrigger=0, offTrigger=0, wandGrip=False, offGrip=False) | inputs)
        return [event for _ in range(int(seconds * 72)) for event in session.step(frame)]

    def perform(self, session, gesture, **held):
        """The events of a whole reference movement, with more buttons held by the hand that does not cast."""
        return [event for f in generate.build_frames(gesture, references.OFF_REST) for event in session.step(
            dict(dt=1 / generate.RATE, head=HEAD, tracked=True, inputs=f["inputs"] | held, right=f["wand"], left=f["off"]))]

    def test_the_buttons_reach_the_game_as_the_mod_leaves_them(self):
        """What the game gets for each control, and nothing more, through the mod's own modules."""
        ear, hip, book, heal, item = (4, -13, 3), (-8, 24, -70), (-8, -24, -70), (2, -12, -31), (2, 12, -31)
        held = (22, -20, -30)
        steps = {
            "jump": [dict(a=True)], "dodge": [dict(b=True)],
            "lock": [dict(rightStickClick=True)], "walk": [dict(leftStickClick=True)],
            "map": [dict(offTrigger=1, left=ear)], "fieldguide": [dict(offGrip=True, left=ear)],
            "book": [dict(offGrip=True, left=book)],
            "heal": [dict(offGrip=True, left=heal)], "item": [dict(offGrip=True, left=item)],
            "drink": [dict(offGrip=True, left=heal), dict(offGrip=True, left=(9, 0, -9))],
            "wand": [dict(wandGrip=True, right=hip), dict(right=hip), dict(wandGrip=True, right=hip)],
            "wheel": [dict(seconds=0.1, offTrigger=1), dict(seconds=0.5)],
            "mountwheel": [dict(seconds=0.1, offTrigger=1), dict(seconds=0.1), dict(seconds=0.1, offTrigger=1)],
            "hands": [dict(wandGrip=True, right=(4, 13, 3))],
            "tutorial": [dict(offTrigger=1, left=(12, -5, -2))],
            "toss": [dict(offGrip=True, seconds=0.5, left=held), *[dict(offGrip=True, seconds=1 / 72, left=(30 + 4 * n, -20, -30)) for n in range(1, 10)],
                     dict(left=(66, -20, -30), seconds=0.2)],
        }
        hover, legs = (42, -18, -32), (5, 0, -75)
        steps["mountbroom"] = [dict(seconds=2), dict(left=hover), dict(left=hover, offGrip=True), dict(left=legs, offGrip=True), dict(left=legs)]
        controls = {c["id"]: c for c in json.loads((generate.ROOT / "studio/controls.json").read_text(encoding="utf-8"))["controls"] if "sends" in c}
        self.assertEqual(set(steps), set(controls))
        for name, frames in steps.items():
            session = live.Session(self.recognizer, dict(context=controls[name].get("conditions", {}), rightHanded=True))
            self.still(session)
            self.still(session, **{hand: place for hand, place in frames[0].items() if hand in ("left", "right")})
            if name == "mountbroom":
                session.say("Spell_UpBroom")
            sent = [cast for step in frames for cast in outputs(self.still(session, **step))]
            on_the_way = [controls[name]["after"]] if "after" in controls[name] else []
            self.assertEqual(sent, on_the_way + controls[name]["sends"] + controls[name].get("also", []), name)
            self.assertEqual(outputs(self.still(session)), [], name)

    def test_the_stick_still_jumps_and_dodges(self):
        for up, button in ((1, "button:A"), (-1, "button:B")):
            session = live.Session(self.recognizer, dict(context={}, rightHanded=True))
            self.still(session)
            self.assertEqual(outputs(self.still(session, rightStick=(0, up))), [button])

    def test_a_potion_is_drunk_at_the_mouth_and_keeps_the_wand_quiet(self):
        session = live.Session(self.recognizer, dict(context={}, rightHanded=True))
        self.still(session, left=(2, -12, -31))
        self.assertEqual(outputs(self.still(session, left=(2, -12, -31), offGrip=True)), ["body:heal"])
        self.assertEqual(outputs(self.still(session, left=(9, 0, -9), offGrip=True)), ["body:drink"])

    def test_a_grip_that_nothing_takes_reaches_the_game(self):
        """The movements only own a grip in front of the body: the first gap of the old simulator."""
        session = live.Session(self.recognizer, dict(context={}, rightHanded=True))
        behind = (-30, 20, -30)
        self.still(session, right=behind)
        self.assertEqual(outputs(self.still(session, right=behind, wandGrip=True)), ["button:RB"])

    def test_a_grip_low_in_front_starts_a_movement(self):
        """Ancient Magic begins where the arm rests, and the grip may come before the hand goes up."""
        low, hip = (30, 20, -64), (0, 24, -64)
        for place, expected in ((low, []), (hip, ["body:stow"])):
            session = live.Session(self.recognizer, dict(context={}, rightHanded=True))
            self.still(session, right=place)
            pressed_and_released = self.still(session, right=place, wandGrip=True) + self.still(session, right=place)
            self.assertEqual(outputs(pressed_and_released), expected, place)

    def test_a_paused_simulator_sends_nothing(self):
        session = live.Session(self.recognizer, dict(context={}, rightHanded=True))
        rest = dict(location=generate.HEAD, direction=(1, 0, 0), right=(0, 1, 0))
        frame = dict(dt=1 / 72, head=HEAD, tracked=True, paused=True, right=rest, left=rest, inputs=dict(wandTrigger=1, offTrigger=1, wandGrip=True, offGrip=True))
        self.assertEqual(outputs([e for _ in range(60) for e in session.step(frame)]), [])

    def recorded(self, folder, name, meant=None, **about):
        """One attempt as the simulator stores it, and the player's answer about it."""
        gesture = next(g for g in self.gestures if g.id == "natural/Spell_Depulso")
        head = dict(location=generate.HEAD, direction=(1, 0, 0))
        frames = [dict(dt=1 / 72, head=head, tracked=True, inputs=f["inputs"], right=f["wand"], left=f["off"], stowed=False)
                  for f in generate.build_frames(gesture, references.OFF_REST)]
        records = [dict(type="attempt", id=name, mode="natural", context={}, rightHanded=True, activity="target",
                        selected="natural/Spell_Levioso", intent="unconfirmed", frames=frames) | about]
        if meant:
            records.append(dict(type="intent", id=name, intent="other", meant=meant))
        with (Path(folder) / "day.jsonl").open("a", encoding="utf-8") as file:
            file.writelines(json.dumps(record) + "\n" for record in records)

    def test_only_a_confirmed_meaning_judges_an_attempt(self):
        with TemporaryDirectory() as folder:
            self.recorded(folder, "a", meant="natural/Spell_Depulso")
            self.recorded(folder, "b", meant="natural/Spell_Accio")
            self.recorded(folder, "c")
            judged = attempts.judge(attempts.read(Path(folder)), self.recognizer)
        self.assertEqual([a["now"] for a in judged], [["spell:Spell_Depulso"]] * 3)
        text = attempts.report(judged)
        self.assertIn("2 attempts with a confirmed meaning, 1 without", text)
        self.assertIn("natural/Spell_Depulso: 1 of 1", text)
        self.assertIn("natural/Spell_Accio: 0 of 1", text)
        self.assertIn("natural/Spell_Levioso > spell:Spell_Depulso", text)

    def test_the_streak_is_reported_per_spell(self):
        def streak(verdict, recognized, miss=None):
            result = dict(miss=miss) if miss else dict(cast="spell:x")
            return dict(activity="streak", selected="natural/Spell_Depulso", recognized=recognized, result=result, streak=dict(verdict=verdict))
        with TemporaryDirectory() as folder:
            self.recorded(folder, "a", **streak("hit", "natural/Spell_Depulso"))
            self.recorded(folder, "b", **streak("miss", None, "no match"))
            self.recorded(folder, "c", **streak("ignored", None, "short"))
            text = attempts.report(attempts.judge(attempts.read(Path(folder)), self.recognizer))
        self.assertIn("0 attempts with a confirmed meaning, 0 without", text)
        self.assertIn("Streak: 2 attempts, 1 ignored", text)
        self.assertIn("natural/Spell_Depulso: 1 of 2 came out, 2 with the current rules\n  1x no match", text)

    def test_the_debug_sequence_asks_for_what_changed_and_says_why(self):
        def state(rules="old", movement="old", result="g/a"):
            ids = ("g/a", "g/b", "g/c", "g/d", "command/x", "command/y")
            return dict(definitions={**dict.fromkeys(ids, "same"), "g/a": rules}, movements={**dict.fromkeys(ids[:4], "same"), "g/a": movement},
                        buttons={"g/a": ["wand grip"], "g/b": [], "g/c": [], "g/d": [], "command/x": ["wand grip"], "command/y": ["free grip"]},
                        results={str(i): dict(asked="g/a", movement=None, gave=result) for i in range(3)}, completed=["command/x", "command/y"], proven=[])

        def chosen(now, wanted=()):
            return {c["id"]: [r["text"] + r.get("other", "") for r in c["reasons"]] for c in selection.choose(now, approved, wanted)}
        approved = {**state(), "first": state()["movements"]}
        self.assertEqual(chosen(state()), {})
        self.assertEqual(chosen(state(rules="new")), {"g/a": ["new limits"], "command/x": ["uses the same button asg/a"]})
        self.assertEqual(chosen(state(result="g/b")), {
            "g/a": ["in the recordings, 0 now right and 3 now wrong"], "g/b": ["is confused withg/a"], "command/x": ["uses the same button asg/a"]})
        # What was recorded for another movement says nothing about the new one.
        self.assertEqual(chosen(state("new", "new", "g/b")), {"g/a": ["new movement"], "command/x": ["uses the same button asg/a"]})
        self.assertEqual(chosen(state(rules="new"), [dict(id="g/d", reason="porque sim"), dict(id="g/gone", reason="?")]), {"g/d": ["porque sim"]})
        self.assertEqual(selection.choose(state(), approved, [dict(id="g/d", reason="x", times=20, step="one"), dict(id="g/d", reason="y", step="two")]),
                         [dict(id="g/d", reasons=[dict(text="x")], times=20, step="one"), dict(id="g/d", reasons=[dict(text="y")], step="two")])

    def test_a_command_is_asked_for_until_the_player_completed_it(self):
        state = dict(definitions={"command/x": "same", "command/y": "same", "g/a": "same"}, movements={"g/a": "same"}, buttons={}, results={}, completed=["command/x"], proven=[])
        chosen = selection.choose(state, {**state, "first": {}}, [])
        self.assertEqual(chosen, [dict(id="command/y", reasons=[dict(text="you have not completed it yet")])])
        attempt = lambda verdict, item: dict(selected=item, activity="debug", streak=dict(verdict=verdict))
        self.assertEqual(selection.completed([attempt("done", "command/x"), attempt("hit", "command/y"), attempt("done", "g/a"),
                                              dict(selected="command/y", activity="free")]), ["command/x"])

    def test_a_gesture_the_player_completed_cleanly_is_not_asked_for_again(self):
        movements = {"g/a": "today"}
        def tried(verdicts, movement="today", gave="g/a", run="r"):
            asked = [dict(id=f"{run}{i}", selected="g/a", movement=movement, streak=dict(run=run, verdict=v)) for i, v in enumerate(verdicts)]
            return asked, movements, {a["id"]: dict(gave=gave) for a in asked}
        self.assertEqual(selection.proven(*tried(["hit", "ignored", "done"])), ["g/a"])
        self.assertEqual(selection.proven(*tried(["hit", "hit"])), [], "not completed")
        self.assertEqual(selection.proven(*tried(["miss", "hit", "done"])), [], "not clean")
        self.assertEqual(selection.proven(*tried(["hit", "done"], movement="before")), [], "another movement")
        self.assertEqual(selection.proven(*tried(["hit", "done"], gave="g/b")), [], "no longer comes out")
        state = dict(definitions={"g/a": "new"}, movements=movements, buttons={}, results={}, completed=[], proven=["g/a"])
        approved = dict(definitions={"g/a": "old"}, movements=movements, results={}, first={})
        self.assertEqual(selection.choose(state, approved, []), [])
        self.assertEqual([c["id"] for c in selection.choose(state, approved, [dict(id="g/a", reason="x")])], ["g/a"])

    def test_the_approved_version_is_the_one_compared_with(self):
        with TemporaryDirectory() as folder:
            folder = Path(folder)
            approved = folder / "approved.json"
            self.enterContext(mock.patch.object(selection, "WANTED", folder / "none.json"))
            self.recorded(folder, "a", activity="streak", selected="natural/Spell_Depulso")
            selection.refresh(folder, folder, approved)
            first = generate.read_json(folder / selection.SELECTION)
            self.assertEqual(first["results"], {"a": dict(asked="natural/Spell_Depulso", movement=None, gave="natural/Spell_Depulso")})
            changed = {**first, "definitions": {**first["definitions"], "natural/Spell_Accio": "other"}}
            generate.write_json(folder / selection.SELECTION, changed)
            selection.approve(folder, folder, approved)
            selection.refresh(folder, folder, approved)
            chosen = generate.read_json(folder / selection.SELECTION)["chosen"]
            self.recorded(folder, "b", activity="streak", selected="natural/Spell_Depulso")
            selection.approve(folder, folder, approved)
            self.assertEqual(sorted(generate.read_json(approved)["results"]), ["a", "b"])
        self.assertEqual((chosen[0]["id"], chosen[0]["reasons"][0]), ("natural/Spell_Accio", dict(text="new limits")))
        self.assertTrue(all(item["id"] in first["definitions"] for item in chosen))

    def test_every_wanted_log_names_something_that_exists(self):
        known = {g.id for g in self.gestures} | {"command/" + c["id"] for c in selection.read_controls() if "sends" in c}
        wanted = generate.read_json(selection.WANTED)
        self.assertEqual([entry["id"] for entry in wanted if not entry["id"].startswith("ride/") and entry["id"] not in known], [])

    def test_every_riding_step_is_taught_on_its_mount(self):
        rides = {guide.id: guide for guide in guides.guides(self.recognizer.catalog) if guide.id.startswith("ride/")}
        steps = [entry for entry in generate.read_json(selection.WANTED) if entry["id"].startswith("ride/")]
        for entry in steps:
            guide = rides[entry["id"]]
            self.assertIn(entry["mount"], guide.mounts, entry["id"])
        keys = [(entry["id"], entry["step"]) for entry in steps]
        self.assertEqual(len(keys), len(set(keys)))
        self.assertEqual({entry["id"] for entry in steps}, set(rides), "every riding movement is in the debug sequence")

    def test_axes_match_the_adapter(self):
        """Forward, outward and up in a reference reach the rules with the same meaning."""
        pose = dict(references.WAND_REST, pitch=30, yaw=20, roll=90)
        read = self.recognizer.lua.execute('''
            local pose, Handed = require("natural_casting/gestures/pose"), {Left=0, Right=1}
            return function(right, left, head)
                local by = {[0]=left, [1]=right, [2]=head}
                local function v(t) return {X=t[1], Y=t[2], Z=t[3]} end
                return (pose.readPose({
                    getControllerLocation=function(i) return v(by[i].location) end,
                    getControllerDirection=function(i) return v(by[i].direction) end,
                    getControllerRightVector=function(i) return v(by[i].right) end,
                }, {isControllerTracked=function() return true end}, Handed.Right))
            end''')
        table = self.recognizer.table
        head = dict(location=generate.HEAD, direction=(1, 0, 0), right=(0, 1, 0))
        wand = read(table(generate.controller(pose, True)), table(generate.controller(references.OFF_REST, False)), table(head))
        for axis in "xyz":
            self.assertAlmostEqual(wand[axis], pose[axis])
        self.assertGreater(wand.fz, 0.4, "a raised tip points up")
        self.assertGreater(wand.fy, 0.2, "an outward tip points right on the right hand")
        self.assertGreater(wand.pz, 0.8, "roll 90 turns the palm up")

    def test_a_failed_run_keeps_the_last_data(self):
        with TemporaryDirectory() as folder:
            index = Path(folder) / "index.json"
            index.write_text('{"source":"old","complete":true,"gestures":[]}', encoding="utf-8")
            with mock.patch.object(generate, "Recognizer", side_effect=RuntimeError("broken rule")), \
                    mock.patch.object(sys, "argv", ["generate.py", "--output", folder]), \
                    mock.patch.object(generate, "yield_to_other_programs"):
                code, events = quietly(generate.main)
            self.assertEqual(code, 1)
            self.assertEqual(events[-1], {"stage": "error", "message": "RuntimeError: broken rule"})
            self.assertEqual(json.loads(index.read_text(encoding="utf-8"))["source"], "old")

    def test_data_is_written_once_the_page_stops_reading_it(self):
        with TemporaryDirectory() as folder, mock.patch.object(generate.time, "sleep"):
            path, replace = Path(folder) / "levioso.json", os.replace
            busy = [PermissionError(5, "Access is denied")] * 2
            def replace_after_reads(source, target):
                if busy:
                    raise busy.pop()
                replace(source, target)
            with mock.patch.object(generate.os, "replace", side_effect=replace_after_reads):
                generate.write_json(path, {"done": True})
            self.assertEqual(generate.read_json(path), {"done": True})

    def test_a_file_that_stays_locked_is_reported(self):
        with mock.patch.object(generate.os, "replace", side_effect=PermissionError(5, "Access is denied")):
            with self.assertRaises(PermissionError):
                generate.replace_when_free("a.tmp", "a.json", patience=0)


if __name__ == "__main__":
    unittest.main()
