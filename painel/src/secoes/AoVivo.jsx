// O que acontece agora: um bloco por subetapa em andamento, com o que ela entrega,
// as fotos do avanço (se a pasta estiver ligada) e o último commit do worker.

import { useState } from 'react';
import Md from '../pecas/Md.jsx';
import { notaNoInicio, tempoRelativo } from '../util.js';

const maiuscula = (t) => t.charAt(0).toUpperCase() + t.slice(1);

// O commit que cita a subetapa ("26.1" não pode casar com "26.10" nem com "26.1.1").
// Os commits de texto (Docs, Painel) falam da subetapa, mas não são o trabalho dela.
function commitDe(ramos, id) {
  const re = new RegExp(`(^|[^\\d.])${id.replace(/\./g, '\\.')}(?!\\.?\\d)`);
  return ramos.find((c) => re.test(c.assunto) && !/^(Docs|Painel)\b/i.test(c.assunto));
}

function Fotos({ fotos, nome }) {
  const [escolhida, setEscolhida] = useState(null);
  const lista = fotos.fotos;
  const foto = lista.find((f) => f.url === escolhida) || lista[0];
  return (
    <div className="fotos">
      <a href={foto.url} target="_blank" rel="noreferrer" title="Abrir a foto inteira">
        <img src={foto.url} alt={`${nome}: ${foto.legenda}`} width="1600" height="900" />
      </a>
      {lista.length > 1 && (
        <ul>
          {lista.map((f, i) => (
            <li key={f.url}>
              <button onClick={() => setEscolhida(f.url)} aria-pressed={f === foto} aria-label={`Ver a foto: ${f.legenda}`} title={f.legenda}>
                <img src={f.url} alt="" width="320" height="180" loading="lazy" />
                <span className="num">{i + 1}</span>
              </button>
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}

export default function AoVivo({ dados, atual, abrir, mudou }) {
  const { inicio, git, fotos } = dados;
  if (!atual) return <p className="vazio">Nenhuma fase em andamento nos planos. O que vem depois está no Rumo.</p>;

  const ramos = git?.ramos || [];
  const validas = atual.subetapas.filter((s) => !s.riscada);
  const abertas = validas.filter((s) => !s.feita);
  // As que o "Agora" do Início cita; se ele não cita nenhuma, a primeira em aberto.
  const agora = notaNoInicio(inicio, atual.arquivo, 'agora') || '';
  const citadas = new Set(agora.match(/\d+(\.\d+)+/g) || []);
  const emCurso = abertas.filter((s) => citadas.has(s.id));
  const mostrar = emCurso.length ? emCurso : abertas.slice(0, 1);
  const espera = notaNoInicio(inicio, atual.arquivo, 'espera você');

  const entregues = validas
    .filter((s) => s.feita)
    .map((s) => ({ ...s, commit: ramos.find((c) => s.hashes.some((h) => h.startsWith(c.hash) || c.hash.startsWith(h))) }))
    .filter((s) => s.commit)
    .sort((a, b) => b.commit.data.localeCompare(a.commit.data))
    .slice(0, 4);
  // Sem foto no que está em andamento (subetapa só de dados, ou que acabou de começar),
  // ficam à vista as da entrega mais recente que tem fotos.
  const comFotos = !mostrar.some((s) => fotos?.[s.id]) && entregues.find((s) => fotos?.[s.id]);

  return (
    <div className="ao-vivo-grade">
      <div className="obras" data-n={Math.min(mostrar.length + (comFotos ? 1 : 0), 3)}>
        {comFotos && (
          <article className="obra">
            <Fotos fotos={fotos[comFotos.id]} nome={comFotos.nome} />
            <h2>
              <button onClick={() => abrir(atual.arquivo, `${comFotos.id} ${comFotos.nome}`)}>
                <span className="num">{comFotos.id}</span> {comFotos.nome}
              </button>
            </h2>
            <p className="obra-commit">
              Pronta {tempoRelativo(comFotos.commit.data)}. As últimas fotos, de {tempoRelativo(fotos[comFotos.id].quando)}.
            </p>
          </article>
        )}
        {mostrar.map((s) => {
          const doTrabalho = fotos?.[s.id];
          const commit = commitDe(ramos, s.id);
          return (
            <article key={s.id} className={`obra ${mudou(atual.arquivo) ? 'mudou' : ''}`}>
              {doTrabalho && <Fotos fotos={doTrabalho} nome={s.nome} />}
              <h2>
                <button onClick={() => abrir(atual.arquivo, `${s.id} ${s.nome}`)}>
                  <span className="num">{s.id}</span> {s.nome}
                </button>
              </h2>
              {s.faz && (
                <p>
                  <Md texto={maiuscula(s.faz)} origem={atual.arquivo} abrir={abrir} inline />
                </p>
              )}
              <p className="obra-sinal">
                {emCurso.length ? 'Em andamento' : 'A primeira em aberto'}
                {s.trilha && `, trilha ${s.trilha}`}
                {doTrabalho && `, ${doTrabalho.total} fotos, a última ${tempoRelativo(doTrabalho.quando)}`}
              </p>
              <p className="obra-commit">
                {commit ? (
                  <>
                    Último commit {tempoRelativo(commit.data)}: <span>{commit.assunto}</span>
                  </>
                ) : (
                  'Ainda sem commit.'
                )}
              </p>
            </article>
          );
        })}
        {!mostrar.length && <p className="vazio">Todas as subetapas da Fase {atual.numero} estão prontas. Falta fechar a fase.</p>}
      </div>

      <aside className="lateral">
        {espera && (
          <div className="espera">
            <h2>Espera você</h2>
            <p>
              <Md texto={maiuscula(espera)} origem="Início.md" abrir={abrir} inline />
            </p>
          </div>
        )}
        {entregues.length > 0 && (
          <div>
            <h2>Últimas entregues</h2>
            <ul className="entregues">
              {entregues.map((s) => (
                <li key={s.id}>
                  <button onClick={() => abrir(atual.arquivo, `${s.id} ${s.nome}`)}>
                    <b>
                      <span className="num">{s.id}</span> {s.nome}
                    </b>
                    <span>{tempoRelativo(s.commit.data)}</span>
                  </button>
                </li>
              ))}
            </ul>
          </div>
        )}
      </aside>
    </div>
  );
}
