"""Merchant Center TSV (build_merchant_feed.py output) -> Criteo product feed (TSV, Google attribute names).

Criteo reads Google-format feeds, so this keeps every column of the Merchant Center feed and changes one thing:
  image_link   images/<item_group_id without hyphens>.jpg in this repo (800x800 sRGB JPG), because Criteo takes
               PNG/JPEG/GIF only and DiKa's CDN serves WebP only. These are the same JPGs the Google Ads feed uses.
Only products that have a JPG are kept. build_google_ads_feed.py makes one for every product with at least one
size in stock, so products sold out in every size drop out, and their sold-out sizes keep availability=out_of_stock.

id = the Meta size id, the same value the site sends in ecommerce.items[].item_id and that the GTM Criteo
tags pass to viewItem / viewBasket / trackTransaction, so feed and tags match.
Usage: python3 build_criteo_feed.py <merchant.tsv> <out.tsv> [min_products]"""
import csv, pathlib, re, sys
from build_google_ads_feed import RAW


def main():
    src, out = sys.argv[1], sys.argv[2]
    min_products = int(sys.argv[3]) if len(sys.argv) > 3 else 150
    img_dir = pathlib.Path("images")
    with open(src, encoding="utf-8", newline="") as f:
        rd = csv.DictReader(f, delimiter="\t")
        header, rows = rd.fieldnames, list(rd)

    kept, groups, dropped = [], set(), set()
    for r in rows:
        pid = re.sub(r"[^0-9a-z]", "", r["item_group_id"].lower())
        if not (img_dir / f"{pid}.jpg").exists():
            dropped.add(r["item_group_id"])
            continue
        r["image_link"] = RAW + f"{pid}.jpg"
        kept.append(r)
        groups.add(r["item_group_id"])

    if len(groups) < min_products:
        raise SystemExit(f"Only {len(groups)} products with an image - output NOT written")
    if len({r["id"] for r in kept}) != len(kept):
        raise SystemExit("Duplicate size IDs - output NOT written")
    with open(out, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=header, delimiter="\t", quoting=csv.QUOTE_MINIMAL, lineterminator="\n")
        w.writeheader()
        w.writerows(kept)
    instock = sum(r["availability"] == "in_stock" for r in kept)
    print(f"criteo: {len(groups)} products, {len(kept)} size rows ({instock} in stock) written; "
          f"{len(dropped)} products left out (sold out in every size, no image)")


if __name__ == "__main__":
    main()
