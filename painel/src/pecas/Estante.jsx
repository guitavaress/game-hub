// A estante: cada fase é uma lombada, mais larga quanto mais subetapas ela tem.
// A fase em andamento sai da fileira e mostra as subetapas, uma marca para cada.

import { useEffect, useRef } from 'react';
import Icone from './Icone.jsx';
import { rotuloNoInicio } from '../util.js';

const ESTADO = { feita: 'feita', andamento: 'em andamento', futura: 'sem data' };

// "Fase 19 Biomas, árvores e céu" → ["19", "Biomas, árvores e céu"]
function lombada({ nome, fase }) {
  if (fase) return [fase, nome.replace(/^Fase\s+\S+\s*/i, '')];
  const varias = nome.match(/^Fases\s+(\d+)\s+a\s+(\d+),?\s*(.*)$/i);
  if (varias) return [`${varias[1]}–${varias[2]}`, varias[3]];
  const v = nome.match(/^(.*)\s(v\d+)$/i);
  return v ? [v[2], v[1]] : ['', nome];
}
const maiuscula = (t) => t.charAt(0).toUpperCase() + t.slice(1);

export default function Estante({ dados, atual, abrir }) {
  const { fases, inicio } = dados;
  const caixa = useRef(null);
  const daVez = useRef(null);
  const validas = atual ? atual.subetapas.filter((s) => !s.riscada) : [];
  const planoDe = (g) => g.fase && fases.find((f) => f.numero === g.fase);

  // Quando não cabe (celular), começa mostrando a fase em andamento.
  const arquivoAtual = atual?.arquivo;
  useEffect(() => {
    const el = caixa.current;
    if (el && daVez.current) el.scrollLeft = daVez.current.offsetLeft - 60;
  }, [arquivoAtual]);

  const total = fases.reduce((s, f) => s + f.total, 0);
  const prontas = fases.reduce((s, f) => s + f.feitas, 0);

  return (
    <div className="estante">
      <div className="prateleira" ref={caixa} role="region" aria-label="As fases do projeto" tabIndex={0}>
        <ol>
          {inicio.gantt.map((g, i) => {
            const plano = planoDe(g);
            const [numero, nome] = lombada(g);
            if (plano && plano === atual) {
              return (
                <li key={g.id || g.nome} className="lombada-atual" ref={daVez}>
                  <button onClick={() => abrir(atual.arquivo)}>
                    <strong className="num">
                      <span className="sr">Fase </span>
                      {atual.numero}
                    </strong>
                    <em>{atual.nome}</em>
                    <span>
                      <span className="num">
                        {atual.feitas} de {atual.total}
                      </span>{' '}
                      prontas
                    </span>
                    <span className="marcas" aria-hidden="true">
                      {validas.map((s) => (
                        <i key={s.id + s.nome} data-feita={s.feita} title={`${s.id} ${s.nome}: ${s.feita ? 'pronta' : 'em aberto'}`} />
                      ))}
                    </span>
                  </button>
                </li>
              );
            }
            // já começou, mas não é a de agora: vale o que o Início diz dela
            const estado = (g.estado === 'andamento' && plano && rotuloNoInicio(inicio, plano.arquivo).toLowerCase()) || ESTADO[g.estado];
            const descricao = `${g.nome}: ${estado}${plano?.total ? `, ${plano.feitas} de ${plano.total} subetapas prontas` : ''}`;
            return (
              <li key={g.id || g.nome} className="lombada" data-e={g.estado} data-cor={i % 4} style={{ '--peso': Math.max(plano?.total || 0, 8) }}>
                <button title={descricao} aria-label={descricao} onClick={() => (plano ? abrir(plano.arquivo) : abrir('Início.md', 'Linha do tempo'))}>
                  {numero && (
                    <b className="num" data-longo={numero.length > 3}>
                      {numero}
                    </b>
                  )}
                  <span>{maiuscula(nome)}</span>
                  {g.estado === 'andamento' && <Icone nome="pausa" tamanho={14} />}
                </button>
              </li>
            );
          })}
        </ol>
      </div>
      <p className="estante-nota">
        <span>
          <b className="num">{prontas}</b> de <b className="num">{total}</b> subetapas prontas, somando as fases que têm plano.
        </span>
        <span>Quanto mais larga a lombada, mais subetapas a fase tem.</span>
      </p>
    </div>
  );
}
