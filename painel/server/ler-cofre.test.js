// Teste do leitor do cofre contra o docs/ de verdade.
// Rodar: npm test (no contêiner ou na máquina, com o Node 22+).
// Ele confere a forma dos dados, não números que mudam a cada dia.

import { test } from 'node:test';
import assert from 'node:assert/strict';
import { join, resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { lerCofre, lerGantt, ligarGantt, lerInicio, lerPlano, lerRoadmap, textoPuro } from './ler-cofre.js';

const aqui = dirname(fileURLToPath(import.meta.url));
const DOCS = resolve(process.env.DOCS || join(aqui, '..', '..', 'docs'));
const cofre = lerCofre(DOCS);

test('acha as fases e exatamente uma em andamento', () => {
  assert.ok(cofre.fases.length >= 10, `só ${cofre.fases.length} fases`);
  const emAndamento = cofre.fases.filter((f) => f.situacao === 'andamento');
  assert.equal(emAndamento.length, 1);
  assert.equal(cofre.faseAtual, emAndamento[0].arquivo);
  const atual = emAndamento[0];
  assert.ok(atual.numero, 'a fase atual tem número');
  assert.ok(atual.total > 0 && atual.feitas <= atual.total);
  assert.ok(atual.paraODono.length > 0, 'o bloco "Para o dono" foi lido');
});

test('a fase atual é a mais nova: nenhum plano feito fica "em andamento"', () => {
  const numeros = cofre.fases.filter((f) => f.total > 0 && Number(f.numero)).map((f) => Number(f.numero));
  const atual = cofre.fases.find((f) => f.arquivo === cofre.faseAtual);
  assert.equal(Number(atual.numero), Math.max(...numeros));
});

test('ROADMAP: item feito, fase do item e a ordem de agora', () => {
  const { proximas } = lerRoadmap(
    '## Próximas fases\n1. o [item 3](#3) e o [item 1](#1);\n2. o [item 2](#2)\n\n### 1. Um — feita na Fase 7\n\n### 2. Dois\n**Feita (2026-01-01):** é a [Fase 8](plans/fase-8.md)\n\n### 3. Três\n**Andamento:** é a [Fase 9](plans/fase-9.md)\n',
  );
  assert.deepEqual(proximas.map((p) => [p.n, p.fase, p.feita]), [[1, '7', true], [2, '8', true], [3, '9', false]]);
  assert.equal(proximas[2].ordem, 0);
  assert.equal(proximas[1].ordem, 1);
});

test('as subetapas têm id, nome e hash quando feitas', () => {
  const f17 = cofre.fases.find((f) => f.numero === '17');
  assert.ok(f17, 'a Fase 17 existe');
  const s = f17.subetapas.find((x) => x.id === '17.4');
  assert.ok(s && s.feita && s.nome.startsWith('Objetos da casa'));
  assert.equal(s.tamanho, 'grande');
  assert.ok(s.hashes.includes('b4a68f2'));
});

test('lê o ROADMAP: versões, próximas fases, parados e feito', () => {
  const { versoes, proximas, parados, feito, produto, horizonte } = cofre.roadmap;
  assert.deepEqual(
    versoes.map((v) => v.id),
    ['V1', 'V2', 'V3', 'V4', 'V5', 'V6'],
  );
  assert.equal(versoes[0].situacao, 'feita');
  assert.ok(proximas.length >= 3 && proximas[0].objetivo);
  assert.ok(parados.length >= 3 && parados[0].porQue);
  assert.ok(feito.length >= 10);
  assert.equal(produto.length, 3);
  assert.ok(horizonte.some((h) => h.titulo));
});

test('lê a visão do ROADMAP: frase, pilares e o fluxo', () => {
  const { visao } = cofre.roadmap;
  assert.match(visao.frase, /launcher/);
  assert.equal(visao.pilares.length, 3);
  assert.ok(visao.pilares.every((p) => p.titulo && p.texto));
  const nomes = visao.fluxo.map((p) => p.nome);
  assert.equal(nomes[0], 'Steam');
  assert.equal(nomes.at(-1), 'Game Hub');
  assert.ok(visao.fluxo.find((p) => p.nome === 'perfil do mundo').nota.includes('bioma'));
});

test('a linha do tempo do Início vira barras com datas', () => {
  const g = cofre.inicio.gantt;
  assert.ok(g.length >= 15);
  assert.ok(g.every((t) => /^\d{4}-\d{2}-\d{2}$/.test(t.inicio) && t.fim >= t.inicio));
  assert.ok(g.some((t) => t.estado === 'andamento'));
  assert.ok(g.some((t) => t.semData));
  assert.ok(cofre.inicio.agora.length > 0);
});

test('Início: o "Agora" traz o plano e os subitens, sem colar listas mais fundas', () => {
  const { agora } = lerInicio(
    '## Agora\n- **Em andamento:** [Fase 9](plans/fase-9.md), com\n  a continuação.\n  - **Agora:** a 9.2 e\n    a 9.3.\n    1. passo fundo\n       que continua\n  - **Espera você:** nada.\n- **Feita:** [Fase 8](plans/fase-8.md#x)\n  1. não cola\n\n## Outra\n- fora\n',
  );
  assert.equal(agora.length, 2);
  assert.equal(agora[0].texto, '**Em andamento:** [Fase 9](plans/fase-9.md), com a continuação.');
  assert.equal(agora[0].plano, 'plans/fase-9.md');
  assert.deepEqual(agora[0].subitens, [
    { rotulo: 'Agora', texto: 'a 9.2 e a 9.3.' },
    { rotulo: 'Espera você', texto: 'nada.' },
  ]);
  assert.equal(agora[1].texto, '**Feita:** [Fase 8](plans/fase-8.md#x)');
  assert.equal(agora[1].plano, 'plans/fase-8.md');
});

test('gantt: a fase que começou é achada pelo nome do plano', () => {
  const g = lerGantt('```mermaid\ngantt\n  section Próximas, sem data\n  Amigos vivos :u27, 2026-01-01, 5d\n  O centro :u28, after u27, 7d\n```');
  const atual = { numero: '27', nome: 'Amigos vivos' };
  ligarGantt(g, [atual], atual);
  assert.deepEqual(g.map((t) => [t.fase, t.estado, t.semData]), [['27', 'andamento', false], ['', 'futura', true]]);
});

test('gantt: "after" e duração em dias', () => {
  const g = lerGantt('```mermaid\ngantt\n  section A\n  Um :done, a, 2026-01-01, 2026-01-05\n  Dois :b, after a, 3d\n```');
  assert.equal(g.length, 2);
  assert.equal(g[1].inicio, '2026-01-05');
  assert.equal(g[1].fim, '2026-01-08');
  assert.equal(g[0].estado, 'feita');
});

test('ideias com status e resumo; tarefas fora dos blocos de código', () => {
  assert.ok(cofre.ideias.length >= 1);
  assert.ok(cofre.ideias.every((i) => i.status && i.titulo));
  // plans/README.md tem "- [ ]" só dentro do modelo (bloco de código): não pode aparecer.
  assert.ok(!cofre.tarefas.some((t) => t.arquivo === 'plans/README.md'));
  assert.ok(cofre.tarefas.some((t) => t.arquivo === 'plans/conferencia-desktop.md'));
});

test('documentos: nada da .obsidian, de _modelos nem de referencias', () => {
  assert.ok(cofre.docs.length >= 20);
  assert.ok(cofre.docs.every((d) => !/(^|\/)(\.obsidian|_modelos|referencias)\//.test(d.arquivo)));
  assert.ok(cofre.docs.some((d) => d.arquivo === 'Início.md'));
});

test('arquivo que não existe não quebra', () => {
  const p = lerPlano(DOCS, join(DOCS, 'plans', 'nao-existe.md'));
  assert.equal(p.subetapas.length, 0);
  assert.equal(textoPuro('**a** [b](c.md) `d`'), 'a b d');
});
