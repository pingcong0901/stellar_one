#!/usr/bin/env python3
"""把定制页功能价目 shared/catalog/custom_features.json 生成为只做新增的数据迁移。

用法：
    python3 scripts/gen_custom_features_migration.py [--json shared/catalog/custom_features.json]
        [--out supabase/migrations/20261222001400_so_custom_features_catalog.sql]

JSON 说明见文件里的 _comment。已存在的 code 不覆盖（之后改价走管理员后台或新迁移）。
"""
import argparse
import json
import re
import sys
from decimal import Decimal
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CODE_RE = re.compile(r"^[a-z][a-z0-9-]{1,39}$")
SERVICE_TYPES = {"app", "web", "system", "design"}
UNITS = {"once", "page", "screen", "video", "hour", "month", "year"}


def q(value):
    return "'" + str(value).replace("'", "''") + "'"


def fail(msg):
    sys.exit(f"错误：{msg}")


def build(data):
    groups, features, seen = [], [], set()
    for g_rank, g in enumerate(data["groups"], start=1):
        code = g["code"]
        if not CODE_RE.match(code) or code in seen:
            fail(f"分组 code 不合法或重复：{code}")
        seen.add(code)
        if g["service_type"] not in SERVICE_TYPES:
            fail(f"{code}: service_type 不合法")
        names = g["name"]
        if len(names) != 3 or not all(n.strip() for n in names):
            fail(f"{code}: name 需要 [zh, en, ms]")
        groups.append(f"  ({q(code)}, {q(g['service_type'])}, {q(g.get('symbol', 'square.grid.2x2'))}, "
                      f"{q(names[0])}, {q(names[1])}, {q(names[2])}, {g_rank})")
        for i_rank, item in enumerate(g["items"], start=1):
            if len(item) not in (10, 11):
                fail(f"{code} 第 {i_rank} 项字段数不对")
            f_code, price, unit, is_from, nzh, nen, nms, dzh, den, dms = item[:10]
            stype = item[10] if len(item) == 11 else g["service_type"]
            if not CODE_RE.match(f_code) or f_code in seen:
                fail(f"功能 code 不合法或重复：{f_code}")
            seen.add(f_code)
            if unit not in UNITS:
                fail(f"{f_code}: unit 不合法")
            if stype not in SERVICE_TYPES:
                fail(f"{f_code}: service_type 不合法")
            sen = Decimal(str(price)) * 100
            if sen <= 0 or sen != sen.to_integral_value():
                fail(f"{f_code}: 价格不合法")
            for label, text, limit in (("name", nzh, 120), ("name", nen, 120), ("name", nms, 120),
                                       ("desc", dzh, 2000), ("desc", den, 2000), ("desc", dms, 2000)):
                if not text.strip() or len(text) > limit:
                    fail(f"{f_code}: {label} 为空或过长")
            if "起" in nzh:
                fail(f"{f_code}: 名称里不要写「起」，用 is_from")
            features.append(
                f"  ({q(f_code)}, {q(code)}, {q(stype)}, {q(unit)}, {'true' if is_from else 'false'}, {int(sen)}, "
                f"{q(nzh)}, {q(nen)}, {q(nms)}, {q(dzh)}, {q(den)}, {q(dms)}, {i_rank})")
    return groups, features


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--json", default=str(ROOT / "shared/catalog/custom_features.json"))
    parser.add_argument("--out", default=str(ROOT / "supabase/migrations/20261222001400_so_custom_features_catalog.sql"))
    args = parser.parse_args()
    data = json.loads(Path(args.json).read_text(encoding="utf-8"))
    groups, features = build(data)
    sql = [
        "-- SO-M3 · 14 定制页功能价目（客户参考版，标「起」为参考起价）",
        "-- 由 scripts/gen_custom_features_migration.py 从 shared/catalog/custom_features.json 生成，勿手改。",
        "-- 只做新增：已存在的 code 不覆盖（之后改价走管理员后台或新迁移）。没有删除类操作。",
        "",
        "insert into public.so_custom_feature_groups (code, service_type, symbol, name_zh, name_en, name_ms, rank) values",
        ",\n".join(groups),
        "on conflict (code) do nothing;",
        "",
        "insert into public.so_custom_features (",
        "  code, group_code, service_type, unit, is_from, price_sen, name_zh, name_en, name_ms, desc_zh, desc_en, desc_ms, rank",
        ") values",
        ",\n".join(features),
        "on conflict (code) do nothing;",
        "",
    ]
    Path(args.out).write_text("\n".join(sql), encoding="utf-8")
    print(f"已生成 {args.out}：{len(groups)} 个分组，{len(features)} 项功能")


if __name__ == "__main__":
    main()
