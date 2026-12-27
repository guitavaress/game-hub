// A fase atual: as subetapas na ordem do plano, cada uma acesa quando fica pronta
// (elas podem ficar prontas fora de ordem), e o bloco "Para o dono" do plano.

import { motion } from 'motion/react';
import Md from '../pecas/Md.jsx';
import Icone from '../pecas/Icone.jsx';
import { notaNoInicio } from '../util.js';

const facil = [0.16, 1, 0.3, 1];

export default function FaseAtual({ atual, inicio, abrir, mudou }) {
  if (!atual) return null;
  const validas = atual.subetapas.filter((s) => !s.riscada);
  // A abertura já mostra o "Agora" e o "Espera você" do Início, que é o mais atual:
  // a versão do plano só aparece quando o Início não diz nada.
  const paraODono = atual.paraODono.filter(
    (item) =>
      !(/^\*\*Agora/i.test(item) && notaNoInicio(inicio, atual.arquivo, 'agora')) &&
      !(/^\*\*Decisões que esperam/i.test(item) && notaNoInicio(inicio, atual.arquivo, 'espera você')),
  );
  const idxAberta = validas.findIndex((s) => !s.feita);

  return (
    <section id="fase" className="secao" aria-labelledby="titulo-fase">
      <div className="secao-cabeca">
        <div>
          <h2 id="titulo-fase">A Fase {atual.numero}, passo a passo</h2>
          <p>Na ordem do plano. Uma subetapa acende quando fica pronta, e isso pode acontecer fora de ordem.</p>
        </div>
        <button className="botao" onClick={() => abrir(atual.arquivo)}>
          <Icone nome="docs" /> Abrir o plano
        </button>
      </div>

      <div className="fase-grade">
        <ol className={`trilha ${mudou(atual.arquivo) ? 'mudou' : ''}`} aria-label={`Subetapas da Fase ${atual.numero}`}>
          {validas.map((s, i) => {
            const estado = s.feita ? 'feita' : i === idxAberta ? 'primeira' : 'aberta';
            const dizer = { feita: 'pronta', primeira: 'primeira em aberto', aberta: 'em aberto' }[estado];
            return (
              <motion.li
                key={s.id + s.nome}
                className="passo"
                data-estado={estado}
                initial={{ opacity: 0, x: -10 }}
                whileInView={{ opacity: 1, x: 0 }}
                viewport={{ once: true, margin: '-40px' }}
                transition={{ duration: 0.45, delay: Math.min(i * 0.05, 0.6), ease: facil }}
              >
                <span className="no" aria-hidden="true" />
                <button onClick={() => abrir(atual.arquivo, `${s.id} ${s.nome}`)} aria-label={`${s.id} ${s.nome}, ${dizer}`}>
                  <span className="passo-id">{s.id}</span>
                  <span className="passo-nome">{s.nome}</span>
                  <span className="passo-meta">
                    {estado === 'primeira' && <span className="chip forte">primeira em aberto</span>}
                    {s.hashes[0] ? <code title="O commit desta subetapa">{s.hashes[0]}</code> : s.tamanho}
                  </span>
                </button>
              </motion.li>
            );
          })}
        </ol>

        <aside className="dono" aria-labelledby="titulo-dono">
          <h3 id="titulo-dono">Para o dono</h3>
          <ul>
            {paraODono.map((item, i) => (
              <li key={i}>
                <Md texto={item} origem={atual.arquivo} abrir={abrir} inline />
              </li>
            ))}
          </ul>
          <p className="dono-status">
            <b>Status no plano:</b> <Md texto={atual.status} origem={atual.arquivo} abrir={abrir} inline />
          </p>
        </aside>
      </div>
    </section>
  );
}
