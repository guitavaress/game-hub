// A linha do tempo do Início.md (o gantt), desenhada aqui do mais novo para o mais
// antigo: o que está em andamento, o que vem depois e o que já foi feito.

import { useEffect, useMemo, useRef } from 'react';
import { motion } from 'motion/react';
import { dataCurta, rotuloNoInicio } from '../util.js';

const DIA = 864e5;
const ms = (d) => new Date(d + 'T00:00:00Z').getTime();
const GRUPOS = [
  { estado: 'andamento', nome: 'Em andamento' },
  { estado: 'futura', nome: 'Depois, sem data' },
  { estado: 'feita', nome: 'Feitas, da mais nova para a mais antiga' },
];

export default function LinhaDoTempo({ inicio, fases, atual, abrir }) {
  const { gantt } = inicio;
  const hoje = Date.now();
  const { ini, fim, marcas, grupos } = useMemo(() => {
    const ini = Math.min(...gantt.map((g) => ms(g.inicio)));
    const fim = Math.max(...gantt.map((g) => ms(g.fim)), Date.now() + 3 * DIA);
    // No máximo umas 10 datas no eixo; as que cairiam em cima do "hoje" ou da borda somem.
    const passo = Math.max(1, Math.ceil((fim - ini) / (10 * 7 * DIA))) * 7 * DIA;
    const fracao = (t) => (t - ini) / (fim - ini);
    const marcas = [];
    for (let t = ini; t <= fim; t += passo) if (Math.abs(fracao(t) - fracao(Date.now())) > 0.09 && fracao(t) < 0.96) marcas.push(t);
    const grupos = GRUPOS.map((g) => {
      const barras = gantt.filter((x) => x.estado === g.estado);
      // o que vem depois fica na ordem em que vai acontecer
      if (g.estado !== 'futura') barras.sort((a, b) => b.inicio.localeCompare(a.inicio) || b.fim.localeCompare(a.fim));
      return { ...g, barras };
    }).filter((g) => g.barras.length);
    return { ini, fim, marcas, grupos };
  }, [gantt]);

  // Quando não cabe (celular), começa mostrando o fim: perto de hoje.
  const caixa = useRef(null);
  useEffect(() => {
    const el = caixa.current;
    if (el && el.scrollWidth > el.clientWidth) el.scrollLeft = el.scrollWidth;
  }, []);

  if (!gantt.length) return null;
  const parte = (t) => (t - ini) / (fim - ini);
  const pct = (t) => `${parte(t) * 100}%`;
  const porNumero = new Map(fases.map((f) => [f.numero, f]));
  let ordem = 0;

  return (
    <section id="tempo" className="secao" aria-labelledby="titulo-tempo">
      <div className="secao-cabeca">
        <div>
          <h2 id="titulo-tempo">Linha do tempo</h2>
          <p>As datas são as do Início. A parte tracejada ainda não aconteceu: ela mostra a ordem, e não um prazo.</p>
        </div>
        <button className="botao" onClick={() => abrir('Início.md', 'Linha do tempo')}>
          Ver no Início
        </button>
      </div>

      <div className="tempo superficie" ref={caixa} tabIndex={0} role="region" aria-label="Linha do tempo das fases">
        <div className="tempo-grade">
          <div className="tempo-eixo" aria-hidden="true">
            {marcas.map((t) => (
              <span key={t} style={{ left: pct(t) }}>
                {dataCurta(new Date(t).toISOString().slice(0, 10))}
              </span>
            ))}
          </div>
          <div className="hoje" style={{ left: `calc(var(--nome) + (100% - var(--nome)) * ${parte(hoje)})` }} aria-hidden="true">
            <span>hoje</span>
          </div>
          {grupos.map((grupo) => (
            <div key={grupo.estado} className="tempo-grupo">
              <h3 className="tempo-secao">
                <span>{grupo.nome}</span>
              </h3>
              {grupo.barras.map((g) => {
                const plano = g.fase ? porNumero.get(g.fase) : null;
                const n = ordem++;
                const larg = Math.max(parte(ms(g.fim)) - parte(ms(g.inicio)), 0.006);
                // quanto da barra já passou (o resto da fase em andamento fica tracejado)
                const passou = g.estado === 'andamento' ? Math.min(1, Math.max(0, (hoje - ms(g.inicio)) / (ms(g.fim) - ms(g.inicio)))) : 1;
                // já começou, mas não é a de agora: o Início diz o que ela espera
                const espera = g.estado === 'andamento' && plano && plano !== atual ? rotuloNoInicio(inicio, plano.arquivo) : '';
                const datas = g.semData ? 'sem data, só a ordem' : `${dataCurta(g.inicio)} a ${dataCurta(g.fim)}`;
                return (
                  <div key={g.id || g.nome} className="tempo-linha" data-e={g.estado}>
                    <div className="tempo-nome" title={g.nome}>
                      {plano ? <button onClick={() => abrir(plano.arquivo)}>{g.nome}</button> : g.nome}
                      <span className="sr">, {datas}</span>
                    </div>
                    <div className="tempo-faixa">
                      <motion.div
                        className="barra"
                        data-e={g.estado}
                        title={`${g.nome}: ${datas}`}
                        style={{ left: pct(ms(g.inicio)), width: `${larg * 100}%`, '--passou': `${passou * 100}%` }}
                        initial={{ scaleX: 0, opacity: 0 }}
                        whileInView={{ scaleX: 1, opacity: 1 }}
                        viewport={{ once: true, margin: '-30px' }}
                        transition={{ duration: 0.7, delay: Math.min(n * 0.045, 0.8), ease: [0.16, 1, 0.3, 1] }}
                      />
                      {espera && (
                        <span className="barra-nota" style={{ left: pct(ms(g.fim)) }}>
                          {espera}
                        </span>
                      )}
                    </div>
                  </div>
                );
              })}
            </div>
          ))}
        </div>
      </div>
    </section>
  );
}
