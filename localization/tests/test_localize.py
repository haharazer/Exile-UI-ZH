import importlib.util
import unittest
from pathlib import Path


MODULE = Path(__file__).parents[1] / "tools" / "localize.py"
SPEC = importlib.util.spec_from_file_location("exile_localize", MODULE)
localize = importlib.util.module_from_spec(SPEC)
assert SPEC.loader
SPEC.loader.exec_module(localize)


class TokenTests(unittest.TestCase):
    def test_txt_value_parser_excludes_quoted_inline_comment(self):
        line = '\tglobal_custom = "custom"\t;## as in "user-defined"'
        match = localize.KEY_VALUE_RE.match(line)
        self.assertIsNotNone(match)
        self.assertEqual(match.group(1).strip(), "global_custom")
        self.assertEqual(match.group(2), "custom")

    def test_txt_value_parser_keeps_quotes_inside_value(self):
        line = '\tlog_betrayal = "Guff "Tiny" Grenn:"'
        match = localize.KEY_VALUE_RE.match(line)
        self.assertIsNotNone(match)
        self.assertEqual(match.group(2), 'Guff "Tiny" Grenn:')

    def test_tokens_can_be_reordered_and_are_localized(self):
        source = "leaguestart: kill brutus in areaid1_1_7_2 (img:arena) ;; upper prison"
        masked, tokens = localize.mask_tokens(source, "zh-CN")
        placeholders = localize.PLACEHOLDER_RE.findall(masked)
        translated = " ".join(reversed(placeholders)) + " 完成步骤"
        restored = localize.restore_tokens(translated, tokens)
        self.assertIn("开荒:", restored)
        self.assertIn("击杀", restored)
        self.assertIn("areaid1_1_7_2", restored)
        self.assertIn("(img:arena)", restored)
        self.assertIn(";;", restored)

    def test_missing_placeholder_is_rejected(self):
        masked, tokens = localize.mask_tokens("enter areaid1_1_2 (img:waypoint)", "zh-TW")
        with self.assertRaises(ValueError):
            localize.restore_tokens(masked.replace("__XUI_TOKEN_001__", ""), tokens)

    def test_condition_values_are_not_translation_units(self):
        value = {"condition": ["league-start", "yes"], "lines": ["kill boss"]}
        strings = [text for _, text in localize.walk_strings(value)]
        self.assertEqual(strings, ["kill boss"])

    def test_quest_label_keeps_syntax_but_localizes_display(self):
        masked, tokens = localize.mask_tokens("take (quest:golden_hand) and (quest:(book))", "zh-TW")
        restored = localize.restore_tokens(masked, tokens)
        self.assertEqual(restored, "take (quest:黃金之手) and (quest:(天賦之書))")

    def test_known_visible_angle_text_and_reward_are_localized(self):
        masked, tokens = localize.mask_tokens(
            '<type_"/passives"_in_chat> then <armor>',
            "zh-CN",
        )
        restored = localize.restore_tokens(masked, tokens)
        self.assertEqual(restored, '<在聊天框中输入_"/passives"> then <护甲>')

    def test_quest_angle_label_uses_official_locale_term(self):
        cn_masked, cn_tokens = localize.mask_tokens("<enemy_at_the_gate>", "zh-CN")
        tw_masked, tw_tokens = localize.mask_tokens("<enemy_at_the_gate>", "zh-TW")
        self.assertEqual(localize.restore_tokens(cn_masked, cn_tokens), "<大门口的敌人>")
        self.assertEqual(localize.restore_tokens(tw_masked, tw_tokens), "<大門口的敵人>")

    def test_unknown_visible_angle_text_is_preserved(self):
        masked, tokens = localize.mask_tokens("<future_upstream_label>", "zh-CN")
        self.assertEqual(localize.restore_tokens(masked, tokens), "<future_upstream_label>")

    def test_marker_semantics_normalize_waypoint_portal_and_direction(self):
        text = (
            "向 __XUI_TOKEN_001__ 前往出口，取得 __XUI_TOKEN_002__，"
            "设置 __XUI_TOKEN_003__"
        )
        tokens = {
            "__XUI_TOKEN_001__": "(img:7)",
            "__XUI_TOKEN_002__": "(img:waypoint)",
            "__XUI_TOKEN_003__": "(img:portal)",
        }
        self.assertEqual(
            localize.restore_tokens(text, tokens),
            "沿 (img:7) 方向前往出口，激活 (img:waypoint)，开启 (img:portal)",
        )

    def test_direction_to_waypoint_is_not_rendered_as_obtaining_an_icon(self):
        text = "向 __XUI_TOKEN_001__ 取得 __XUI_TOKEN_002__"
        tokens = {
            "__XUI_TOKEN_001__": "(img:2)",
            "__XUI_TOKEN_002__": "(img:waypoint)",
        }
        self.assertEqual(
            localize.restore_tokens(text, tokens),
            "沿 (img:2) 方向前进，激活 (img:waypoint)",
        )

    def test_crafting_recipe_icon_uses_unlock_semantics(self):
        text = "取得 __XUI_TOKEN_001__"
        tokens = {"__XUI_TOKEN_001__": "(img:craft)"}
        self.assertEqual(
            localize.restore_tokens(text, tokens),
            "解锁 (img:craft) 工艺配方",
        )

    def test_wrapped_quest_label_can_have_distinct_meaning(self):
        original = localize._QUEST_LABELS
        try:
            localize._QUEST_LABELS = {"zh-CN": {"eye": "欲望之眼", "(eye)": "愤怒之眼"}}
            self.assertEqual(localize.localized_quest_token("(quest:eye)", "zh-CN"), "(quest:欲望之眼)")
            self.assertEqual(localize.localized_quest_token("(quest:(eye))", "zh-CN"), "(quest:(愤怒之眼))")
        finally:
            localize._QUEST_LABELS = original

    def test_reused_eye_label_uses_source_context(self):
        original = localize._QUEST_LABELS
        try:
            localize._QUEST_LABELS = {"zh-CN": {"(eye)": "愤怒之眼", "(eye_of_conquest)": "征服之眼"}}
            token = localize.localized_quest_token("(quest:(eye))", "zh-CN", "kill queen (quest:(eye))")
            self.assertEqual(token, "(quest:(征服之眼))")
        finally:
            localize._QUEST_LABELS = original

    def test_renderer_boundaries_stop_chinese_color_bleed(self):
        text = "__XUI_TOKEN_001__起点与 __XUI_TOKEN_002__黑渊危机位于对角"
        tokens = {"__XUI_TOKEN_001__": "(color:cc99ff)", "__XUI_TOKEN_002__": "arena:"}
        self.assertEqual(localize.restore_tokens(text, tokens), "(color:cc99ff)起点 与 arena:黑渊危机 位于对角")

    def test_quest_label_does_not_color_following_clause(self):
        text = "寻找 __XUI_TOKEN_001__，取得 __XUI_TOKEN_002__"
        tokens = {"__XUI_TOKEN_001__": "(quest:奴隶少女)", "__XUI_TOKEN_002__": "(quest:不灭之火)"}
        self.assertEqual(localize.restore_tokens(text, tokens), "寻找 (quest:奴隶少女) , 取得 (quest:不灭之火)")

    def test_tw_hybrid_keeps_simplified_prose_and_replaces_terms(self):
        replace = localize.tw_term_replacer([
            {"name_zh": "火葬场", "name_tw": "火葬場"},
            {"name_zh": "卡尔莉萨", "name_tw": "卡爾麗莎"},
        ])
        self.assertEqual(replace("找到并进入火葬场，寻找卡尔莉萨"), "找到并进入火葬場，寻找卡爾麗莎")

    def test_tw_hybrid_prefers_area_over_ambiguous_quest_title(self):
        replace = localize.tw_term_replacer([
            {"category": "quests", "name_zh": "神权之塔", "name_tw": "神之權杖"},
            {"category": "area", "name_zh": "神权之塔", "name_tw": "神權之塔"},
        ])
        self.assertEqual(replace("进入神权之塔"), "进入神權之塔")

    def test_tw_hybrid_prefers_runtime_area_table(self):
        replace = localize.tw_term_replacer([
            {"category": "area", "name_zh": "广场遗迹", "name_tw": "殘摧大廣場"},
            {"category": "areas", "name_zh": "广场遗迹", "name_tw": "大廣場廢墟"},
        ])
        self.assertEqual(replace("进入广场遗迹"), "进入大廣場廢墟")

    def test_tw_hybrid_resolves_same_priority_collision_from_source(self):
        glossary = [
            {"category": "areas", "name_en": "The Ravaged Square", "name_zh": "广场遗迹", "name_tw": "殘摧大廣場"},
            {"category": "areas", "name_en": "The Ruined Square", "name_zh": "广场遗迹", "name_tw": "大廣場廢墟"},
        ]
        replace = localize.tw_term_replacer(glossary)
        unit = {"source": "reach areaid1_5_3b ;; ruined square"}
        self.assertEqual(localize.hybridize_unit_text("到达广场遗迹", unit, glossary, replace), "到达大廣場廢墟")

    def test_tw_hybrid_localizes_act7_internal_terms(self):
        glossary = [
            {"category": "item", "name_en": "utility_flask", "name_zh": "功能药剂", "name_tw": "功能藥劑"},
            {"category": "mechanic", "name_en": "vaaled", "name_zh": "瓦尔化", "name_tw": "瓦爾化"},
        ]
        replace = localize.tw_term_replacer(glossary)
        unit = {"source": "optional: vaaled utility_flask"}
        text = "可选: 瓦尔化的功能药剂"
        self.assertEqual(
            localize.hybridize_unit_text(text, unit, glossary, replace),
            "可选: 瓦爾化的功能藥劑",
        )

    def test_duplicate_upstream_kill_controls_render_once(self):
        text = "找到并__XUI_TOKEN_001____XUI_TOKEN_002__ 德瑞"
        tokens = {
            "__XUI_TOKEN_001__": "击杀",
            "__XUI_TOKEN_002__": "击杀",
        }
        self.assertEqual(localize.restore_tokens(text, tokens), "找到并击杀 德瑞")

    def test_tw_context_does_not_reexpand_term_containing_cn_name(self):
        glossary = [
            {"category": "area", "name_en": "The Tunnel", "name_zh": "隧道", "name_tw": "隧道遺跡"},
            {"category": "areas", "name_en": "The Tunnel", "name_zh": "隧道", "name_tw": "隧道遺跡"},
        ]
        replace = localize.tw_term_replacer(glossary)
        unit = {"source": "enter areaid2_9_7 ;; the tunnel"}
        self.assertEqual(
            localize.hybridize_unit_text("进入隧道", unit, glossary, replace),
            "进入隧道遺跡",
        )


if __name__ == "__main__":
    unittest.main()
