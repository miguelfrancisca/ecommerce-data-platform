"""Perfil rápido dos CSVs em data/raw/ — Semana 1.

Sem dependências externas. Para cada ficheiro mostra: linhas, colunas,
% de nulos por coluna e valores distintos das colunas *_id / *_unique_id.
Usa isto para confirmar grão e chaves e preencher docs/data-dictionary.md.

Uso: python3 src/profile_raw.py
"""

import csv
from collections import defaultdict
from pathlib import Path

RAW = Path(__file__).resolve().parents[1] / "data" / "raw"


def profile(path: Path) -> None:
    with path.open(newline="", encoding="utf-8") as fh:
        reader = csv.DictReader(fh)
        columns = reader.fieldnames or []
        nulls = defaultdict(int)
        distinct = {c: set() for c in columns if c.endswith("_id")}
        rows = 0
        for row in reader:
            rows += 1
            for col in columns:
                value = row[col]
                if value is None or value == "":
                    nulls[col] += 1
                elif col in distinct:
                    distinct[col].add(value)

    print(f"\n{path.name} — {rows:,} linhas, {len(columns)} colunas")
    for col in columns:
        pct = (nulls[col] / rows * 100) if rows else 0
        extra = f" | distintos: {len(distinct[col]):,}" if col in distinct else ""
        print(f"  {col:<45} nulos: {pct:5.1f}%{extra}")


def main() -> None:
    files = sorted(RAW.glob("*.csv"))
    if not files:
        raise SystemExit(f"Sem CSVs em {RAW} — descarrega primeiro o dataset Olist.")
    for path in files:
        profile(path)


if __name__ == "__main__":
    main()
