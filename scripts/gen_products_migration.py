#!/usr/bin/env python3
"""把商品定稿 m1-products-seed.json 生成为只做新增的商品目录迁移。

用法：
    python3 scripts/gen_products_migration.py <m1-products-seed.json> [--out supabase/migrations/<编号>_so_products_catalog.sql]

JSON 格式：数组，或 {"products": [...]}。每个商品字段与 so_products 列同名：
    sku, category(website|system|ai|service), name_zh, name_en, name_ms,
    summary_zh/en/ms（可选）, price_sen（整数，含税，或用 price_myr 给 RM 金额）,
    billing_type(one_time|yearly，可选，默认 one_time), delivery_zh/en/ms（可选）,
    stock（可选，null=不限）, rank（可选）, cover_url（可选）
deposit_ratio 按已定口径自动推导：RM3,000 及以下全款(1.0)，RM3,888 及以上 50% 订金(0.5)；
JSON 里写了 deposit_ratio 时必须与推导一致，否则报错。
佣金比例不在这里生成（不进公开仓库），由管理员在后台写 so_product_commissions。
"""
import argparse
import json
import re
import sys
from decimal import Decimal
from pathlib import Path

CATEGORIES = {"website", "system", "ai", "service"}
SKU_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9_-]{1,39}$")
FULL_MAX_SEN = 300000     # RM3,000
DEPOSIT_MIN_SEN = 388800  # RM3,888
EXPECTED_COUNT = 16


def q(value):
    if value is None:
        return "null"
    return "'" + str(value).replace("'", "''") + "'"


def fail(msg):
    sys.exit(f"错误：{msg}")


def product_row(p, idx):
    sku = p.get("sku")
    if not isinstance(sku, str) or not SKU_RE.match(sku):
        fail(f"第 {idx} 个商品 sku 不合法：{sku!r}")
    if p.get("category") not in CATEGORIES:
        fail(f"{sku}: category 必须是 {sorted(CATEGORIES)}")
    for k in ("name_zh", "name_en", "name_ms"):
        if not isinstance(p.get(k), str) or not p[k].strip():
            fail(f"{sku}: 缺少 {k}")
        if "起" in p[k] or re.search(r"\bfrom\b|\bdari\b", p[k], re.I):
            fail(f"{sku}: {k} 不能带「起」/from/dari")
    if "price_sen" in p and "price_myr" in p and Decimal(str(p["price_myr"])) * 100 != p["price_sen"]:
        fail(f"{sku}: price_sen 与 price_myr 不一致")
    if p.get("currency", "myr") != "myr":
        fail(f"{sku}: currency 只能是 myr")
    if p.get("is_active", True) is not True:
        fail(f"{sku}: 目录迁移只收录上架商品（is_active=true）")
    if "price_sen" in p:
        price = p["price_sen"]
    elif "price_myr" in p:
        price = Decimal(str(p["price_myr"])) * 100
        if price != price.to_integral_value():
            fail(f"{sku}: price_myr 精度超过 sen")
        price = int(price)
    else:
        fail(f"{sku}: 缺少 price_sen / price_myr")
    if not isinstance(price, int) or price <= 0:
        fail(f"{sku}: 价格必须是正整数 sen")
    if price <= FULL_MAX_SEN:
        ratio = Decimal("1.00")
    elif price >= DEPOSIT_MIN_SEN:
        ratio = Decimal("0.50")
    else:
        fail(f"{sku}: 价格 RM{price / 100:.2f} 落在 RM3,000–RM3,888 之间，收款比例口径未定义")
    if "deposit_ratio" in p and Decimal(str(p["deposit_ratio"])) != ratio:
        fail(f"{sku}: deposit_ratio={p['deposit_ratio']} 与价格口径推导的 {ratio} 不一致")
    billing = p.get("billing_type", "one_time")
    if billing not in ("one_time", "yearly"):
        fail(f"{sku}: billing_type 必须是 one_time / yearly")
    values = [
        q(sku), q(p["category"]), q(p["name_zh"]), q(p["name_en"]), q(p["name_ms"]),
        q(p.get("summary_zh", "")), q(p.get("summary_en", "")), q(p.get("summary_ms", "")),
        str(price), q(billing), str(ratio),
        q(p.get("delivery_zh", "")), q(p.get("delivery_en", "")), q(p.get("delivery_ms", "")),
        "null" if p.get("stock") is None else str(int(p["stock"])),
        str(int(p.get("rank", idx * 10))), q(p.get("cover_url")),
    ]
    return "  (" + ", ".join(values) + ")"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("seed")
    ap.add_argument("--out", default="supabase/migrations/20261222001100_so_products_catalog.sql")
    ap.add_argument("--allow-count", type=int, default=EXPECTED_COUNT)
    args = ap.parse_args()

    data = json.loads(Path(args.seed).read_text(encoding="utf-8"))
    products = data["products"] if isinstance(data, dict) else data
    if len(products) != args.allow_count:
        fail(f"商品数 {len(products)}，应为 {args.allow_count}")
    skus = [p.get("sku") for p in products]
    if len(set(skus)) != len(skus):
        fail("sku 重复")
    rows = ",\n".join(product_row(p, i + 1) for i, p in enumerate(products))

    sql = f"""-- SO-M2 · 11 商品目录：{len(products)} 个标准 MYR SKU（由 scripts/gen_products_migration.py 从商品定稿生成，勿手改）
-- 展示价为含税价（目前无 SST）；RM3,000 及以下全款，RM3,888 及以上收 50% 启动订金。
-- 只做新增：已存在的 sku 不覆盖（之后改价走管理员后台或新迁移）。

insert into public.so_products (
  sku, category, name_zh, name_en, name_ms, summary_zh, summary_en, summary_ms,
  price_sen, billing_type, deposit_ratio, delivery_zh, delivery_en, delivery_ms, stock, rank, cover_url
) values
{rows}
on conflict (sku) do nothing;
"""
    Path(args.out).write_text(sql, encoding="utf-8")
    print(f"已生成 {args.out}（{len(products)} 个商品）")


if __name__ == "__main__":
    main()
