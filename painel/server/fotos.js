// As fotos do avanço de cada subetapa, de uma pasta FORA do repositório (FOTOS).
// Vem desligado: sem a pasta, o painel mostra só o texto. Aqui só se lê.
//
// Como uma pasta de fotos acha a subetapa dela, nesta ordem:
//   1. o número está no nome da pasta (mapa-26.9);
//   2. o texto de entrega dela cita a pasta (entrega-26.8.md → casas-acesas);
//   3. a primeira palavra da pasta aparece no nome de uma única subetapa (castelo).
// O que não casa com nenhuma fica de fora, em vez de ir para o lugar errado.

import { readdirSync, readFileSync, realpathSync, statSync } from 'node:fs';
import { extname, join, sep } from 'node:path';

const IMAGEM = new Set(['.png', '.jpg', '.jpeg', '.webp']);
const POR_SUBETAPA = 6;
const MAIS_FUNDO = 3;

const lerPasta = (p) => {
  try {
    return readdirSync(p, { withFileTypes: true });
  } catch {
    return [];
  }
};
const palavras = (t) =>
  t
    .normalize('NFD')
    .replace(/\p{Diacritic}/gu, '')
    .toLowerCase()
    .split(/[^a-z0-9.]+/)
    .filter(Boolean);

// Todas as fotos de uma pasta (e das de dentro), sem as folhas de montagem.
function fotosDe(pasta, fundo = 0) {
  const achadas = [];
  for (const e of lerPasta(pasta)) {
    const caminho = join(pasta, e.name);
    if (e.isDirectory() && fundo < MAIS_FUNDO) achadas.push(...fotosDe(caminho, fundo + 1));
    else if (e.isFile() && IMAGEM.has(extname(e.name).toLowerCase()) && !/^folha/i.test(e.name)) {
      try {
        achadas.push({ caminho, pasta, nome: e.name, quando: statSync(caminho).mtimeMs });
      } catch {
        /* sumiu no meio da leitura */
      }
    }
  }
  return achadas;
}

// "2_larga_trabalha_22h.png" → "larga trabalha 22h"
const legenda = (nome) => nome.replace(/\.\w+$/, '').replace(/^\d+[_-]/, '').replace(/[_-]+/g, ' ');

export function donoDaPasta(pasta, subetapas, entregas) {
  const comNumero = subetapas.find((s) => pasta.split(/[_-]/).includes(s.id));
  if (comNumero) return comNumero.id;
  const citada = [...entregas].find(([, texto]) => new RegExp(`fase-\\d+[\\\\/]${pasta.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}(?![\\w-])`).test(texto));
  if (citada) return citada[0];
  const [primeira] = palavras(pasta);
  const comNome = subetapas.filter((s) => palavras(s.nome).includes(primeira));
  return comNome.length === 1 ? comNome[0].id : '';
}

export function lerFotos(raiz, fase) {
  if (!raiz || !fase?.numero) return {};
  const base = join(raiz, `fase-${fase.numero}`);
  const itens = lerPasta(base);
  const entregas = new Map();
  for (const e of itens) {
    const id = e.isFile() && e.name.match(/^entrega-([\d.]*\d)[a-z]?\.md$/)?.[1];
    if (id) entregas.set(id, (entregas.get(id) || '') + readFileSync(join(base, e.name), 'utf8'));
  }
  const porId = new Map();
  for (const e of itens) {
    if (!e.isDirectory()) continue;
    const id = donoDaPasta(e.name, fase.subetapas, entregas);
    if (id) porId.set(id, [...(porId.get(id) || []), ...fotosDe(join(base, e.name))]);
  }
  const saida = {};
  for (const [id, todas] of porId) {
    if (!todas.length) continue;
    const nova = todas.reduce((a, b) => (b.quando > a.quando ? b : a));
    // A última leva: as fotos da pasta mais nova, uma por ângulo (sem repetir por hora do dia).
    const angulos = new Map();
    for (const f of todas.filter((x) => x.pasta === nova.pasta).sort((a, b) => a.nome.localeCompare(b.nome, 'pt', { numeric: true }))) {
      angulos.set(f.nome.replace(/[_-]\d+h(?=[._-])/i, ''), f); // fica a última hora: a noite
    }
    saida[id] = {
      total: todas.length,
      quando: new Date(nova.quando).toISOString(),
      fotos: [...angulos.values()].slice(0, POR_SUBETAPA).map((f) => ({
        url: `/fotos${f.caminho.slice(raiz.length).split(sep).map(encodeURIComponent).join('/')}?v=${Math.round(f.quando)}`,
        legenda: legenda(f.nome),
      })),
    };
  }
  return saida;
}

// O caminho real de uma foto pedida, ou null se ela sair da pasta ou não for imagem.
export function acharFoto(raiz, pedido) {
  if (!raiz || !IMAGEM.has(extname(pedido).toLowerCase())) return null;
  try {
    const base = realpathSync(raiz);
    const real = realpathSync(join(base, pedido));
    return real.startsWith(base + sep) && statSync(real).isFile() ? real : null;
  } catch {
    return null;
  }
}
