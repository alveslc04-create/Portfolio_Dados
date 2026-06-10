"""
Análise da Inflação IPCA por Categoria (2020–2024)
Fonte de dados: API do Banco Central do Brasil (BCB)
Autor: Lucas Ramos Alves
"""

import requests
import pandas as pd
import matplotlib.pyplot as plt
import matplotlib.ticker as mticker
import seaborn as sns
from datetime import datetime

# ── Configuração visual ────────────────────────────────────────────────────────
sns.set_theme(style="whitegrid", palette="muted")
plt.rcParams["figure.dpi"] = 130
plt.rcParams["font.family"] = "sans-serif"

# ── 1. COLETA DE DADOS VIA API BCB ─────────────────────────────────────────────
# Séries do SGS/BCB para cada grupo do IPCA
# Fonte: https://dadosabertos.bcb.gov.br/dataset/índice-de-preços-ao-consumidor-amplo
SERIES = {
    "Alimentação e Bebidas":   1635,
    "Habitação":               1636,
    "Artigos Residenciais":    1637,
    "Vestuário":               1638,
    "Transportes":             1639,
    "Saúde e Cuidados":        1640,
    "Despesas Pessoais":       1641,
    "Educação":                1642,
    "Comunicação":             1643,
    "IPCA Geral":              433,
}

DATA_INICIO = "01/01/2020"
DATA_FIM    = "31/12/2024"

def buscar_serie(codigo: int, nome: str) -> pd.DataFrame:
    """Busca uma série temporal no SGS do Banco Central."""
    url = (
        f"https://api.bcb.gov.br/dados/serie/bcdata.sgs.{codigo}/dados"
        f"?formato=json&dataInicial={DATA_INICIO}&dataFinal={DATA_FIM}"
    )
    resp = requests.get(url, timeout=15)
    resp.raise_for_status()
    df = pd.DataFrame(resp.json())
    df["data"]  = pd.to_datetime(df["data"], dayfirst=True)
    df["valor"] = df["valor"].astype(float)
    df["categoria"] = nome
    return df[["data", "categoria", "valor"]]


print("🔄 Coletando dados da API do Banco Central...")
frames = []
for nome, codigo in SERIES.items():
    try:
        frames.append(buscar_serie(codigo, nome))
        print(f"   ✅ {nome}")
    except Exception as e:
        print(f"   ❌ Erro em '{nome}': {e}")

df_raw = pd.concat(frames, ignore_index=True)
print(f"\n✅ {len(df_raw)} registros coletados.\n")

# ── 2. TRATAMENTO DOS DADOS ────────────────────────────────────────────────────
df_raw["ano"] = df_raw["data"].dt.year

# Inflação acumulada por ano e categoria (soma das variações mensais)
df_anual = (
    df_raw.groupby(["ano", "categoria"])["valor"]
    .sum()
    .reset_index()
    .rename(columns={"valor": "acumulado_ano"})
)

# Inflação acumulada total no período (2020–2024) por categoria
df_total = (
    df_raw[df_raw["categoria"] != "IPCA Geral"]
    .groupby("categoria")["valor"]
    .sum()
    .reset_index()
    .rename(columns={"valor": "acumulado_periodo"})
    .sort_values("acumulado_periodo", ascending=False)
)

# ── 3. VISUALIZAÇÕES ───────────────────────────────────────────────────────────

# ── Gráfico 1: Categorias que mais subiram no período ─────────────────────────
fig, ax = plt.subplots(figsize=(10, 6))
colors = ["#c0392b" if v == df_total["acumulado_periodo"].max()
          else "#2980b9" for v in df_total["acumulado_periodo"]]
bars = ax.barh(df_total["categoria"], df_total["acumulado_periodo"], color=colors)
ax.bar_label(bars, fmt="%.1f%%", padding=4, fontsize=9)
ax.set_xlabel("Variação Acumulada (%)", fontsize=11)
ax.set_title("IPCA por Categoria — Acumulado 2020–2024", fontsize=13, fontweight="bold")
ax.xaxis.set_major_formatter(mticker.FormatStrFormatter("%.0f%%"))
plt.tight_layout()
plt.savefig("/mnt/user-data/outputs/ipca_categorias_acumulado.png")
plt.close()
print("📊 Gráfico 1 salvo: ipca_categorias_acumulado.png")

# ── Gráfico 2: Evolução anual do IPCA Geral ───────────────────────────────────
df_geral = df_anual[df_anual["categoria"] == "IPCA Geral"].copy()
fig, ax = plt.subplots(figsize=(8, 5))
ax.plot(df_geral["ano"], df_geral["acumulado_ano"], marker="o", linewidth=2.5,
        color="#2980b9", markersize=8)
for _, row in df_geral.iterrows():
    ax.annotate(f'{row["acumulado_ano"]:.1f}%',
                (row["ano"], row["acumulado_ano"]),
                textcoords="offset points", xytext=(0, 10), ha="center", fontsize=10)
ax.set_title("IPCA Geral — Variação Anual (2020–2024)", fontsize=13, fontweight="bold")
ax.set_xlabel("Ano", fontsize=11)
ax.set_ylabel("Variação Anual (%)", fontsize=11)
ax.yaxis.set_major_formatter(mticker.FormatStrFormatter("%.1f%%"))
plt.tight_layout()
plt.savefig("/mnt/user-data/outputs/ipca_geral_anual.png")
plt.close()
print("📊 Gráfico 2 salvo: ipca_geral_anual.png")

# ── Gráfico 3: Heatmap — categorias × anos ────────────────────────────────────
df_pivot = (
    df_anual[df_anual["categoria"] != "IPCA Geral"]
    .pivot(index="categoria", columns="ano", values="acumulado_ano")
)
fig, ax = plt.subplots(figsize=(10, 7))
sns.heatmap(df_pivot, annot=True, fmt=".1f", cmap="RdYlGn_r",
            linewidths=0.5, ax=ax, cbar_kws={"label": "Variação (%)"})
ax.set_title("Heatmap IPCA — Variação por Categoria e Ano", fontsize=13, fontweight="bold")
ax.set_xlabel("Ano", fontsize=11)
ax.set_ylabel("")
plt.tight_layout()
plt.savefig("/mnt/user-data/outputs/ipca_heatmap.png")
plt.close()
print("📊 Gráfico 3 salvo: ipca_heatmap.png")

# ── 4. RELATÓRIO RESUMIDO ──────────────────────────────────────────────────────
cat_maior = df_total.iloc[0]
cat_menor = df_total.iloc[-1]
ipca_total = df_anual[df_anual["categoria"] == "IPCA Geral"]["acumulado_ano"].sum()

print("\n" + "="*55)
print("  RESUMO DA ANÁLISE — IPCA 2020–2024")
print("="*55)
print(f"  Inflação acumulada (IPCA Geral): {ipca_total:.1f}%")
print(f"  Categoria que mais subiu : {cat_maior['categoria']} ({cat_maior['acumulado_periodo']:.1f}%)")
print(f"  Categoria que menos subiu: {cat_menor['categoria']} ({cat_menor['acumulado_periodo']:.1f}%)")
print("="*55)

# Salvar CSV limpo para o portfólio
df_raw.to_csv("/mnt/user-data/outputs/ipca_dados_brutos.csv", index=False)
df_anual.to_csv("/mnt/user-data/outputs/ipca_acumulado_anual.csv", index=False)
print("\n💾 CSVs salvos para análise futura.")
print("\n✅ Análise concluída com sucesso!")


