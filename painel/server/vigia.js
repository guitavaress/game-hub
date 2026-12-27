// Vigia o cofre: a cada 2 s confere a data e o tamanho de cada .md e do git.
// É por "polling" (conferir de tempo em tempo) porque, no Docker do Windows,
// o aviso de "arquivo mudou" do sistema não atravessa para dentro do contêiner.

import { readdirSync, statSync } from 'node:fs';
import { join, relative, sep } from 'node:path';
import { listarMarkdown } from './ler-cofre.js';

function assinatura(caminho) {
  try {
    const st = statSync(caminho);
    return `${st.mtimeMs}:${st.size}`;
  } catch {
    return 'sumiu';
  }
}

// Os arquivos (ou só as pastas) de dentro de uma pasta, em qualquer nível.
function arquivosDe(pasta, tipo = 'arquivos') {
  let itens = [];
  try {
    itens = readdirSync(pasta, { withFileTypes: true });
  } catch {
    return [];
  }
  return itens.flatMap((e) => {
    const p = join(pasta, e.name);
    if (e.isDirectory()) return tipo === 'dirs' ? [p, ...arquivosDe(p, tipo)] : arquivosDe(p, tipo);
    return tipo === 'dirs' ? [] : [p];
  });
}

// Fotografa o estado atual: { 'plans/fase-17.md': '1730...:2048', ... }
function fotografar(docs, repo) {
  const foto = new Map();
  for (const p of listarMarkdown(docs)) foto.set(relative(docs, p).split(sep).join('/'), assinatura(p));
  // logs/HEAD muda a cada commit, checkout e merge.
  // Em logs/refs/heads/ há um arquivo por branch: é onde aparecem os commits dos workers.
  const ramos = arquivosDe(join(repo, '.git', 'logs', 'refs', 'heads'));
  foto.set('(git)', [join(repo, '.git', 'logs', 'HEAD'), join(repo, '.git', 'HEAD'), ...ramos].map(assinatura).join('|'));
  return foto;
}

// Chama aoMudar(listaDeArquivos) quando algo muda. Devolve uma função para parar.
export function vigiar(docs, repo, aoMudar, intervalo = 2000) {
  let antes = fotografar(docs, repo);
  const timer = setInterval(() => {
    const agora = fotografar(docs, repo);
    const mudou = [];
    for (const [arq, sig] of agora) if (antes.get(arq) !== sig) mudou.push(arq);
    for (const arq of antes.keys()) if (!agora.has(arq)) mudou.push(arq);
    antes = agora;
    if (mudou.length) aoMudar(mudou);
  }, intervalo);
  return () => clearInterval(timer);
}

// As fotos ficam à parte e com mais folga: no Docker do Windows, olhar muitas pastas é lento.
// pastaDe() devolve só a pasta da fase atual (ou '' com as fotos desligadas).
export function vigiarFotos(pastaDe, aoMudar, intervalo = 15_000) {
  const ver = () => {
    const pasta = pastaDe();
    return pasta ? [pasta, ...arquivosDe(pasta, 'dirs')].map((p) => p + assinatura(p)).join('|') : '';
  };
  let antes = ver();
  const timer = setInterval(() => {
    const agora = ver();
    if (agora === antes) return;
    antes = agora;
    aoMudar(['(fotos)']);
  }, intervalo);
  return () => clearInterval(timer);
}
