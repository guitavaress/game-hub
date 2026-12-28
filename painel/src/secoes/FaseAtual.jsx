// A fase atual: as subetapas na ordem do plano, cada uma acesa quando fica pronta
// (elas podem ficar prontas fora de ordem), e o bloco "Para o dono" do plano.

import Md from '../pecas/Md.jsx';
import Icone from '../pecas/Icone.jsx';
import { notaNoInicio } from '../util.js';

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
  // As que o "Agora" do Início cita estão em andamento (pode haver mais de um worker);
  // se ele não cita nenhuma, só dá para apontar a primeira em aberto.
  const citadas = new Set((notaNoInicio(inicio, atual.arquivo, 'agora') || '').match(/\d+(\.\d+)+/g) || []);
  const emCurso = validas.filter((s) => !s.feita && citadas.has(s.id));
  const marcadas = emCurso.length ? emCurso : validas.filter((s) => !s.feita).slice(0, 1);
  const marca = emCurso.length ? 'em andamento' : 'primeira em aberto';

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
          {validas.map((s) => {
            const estado = s.feita ? 'feita' : marcadas.includes(s) ? 'primeira' : 'aberta';
            const dizer = { feita: 'pronta', primeira: marca, aberta: 'em aberto' }[estado];
            return (
              <li key={s.id + s.nome} className="passo" data-estado={estado}>
                <span className="no" aria-hidden="true" />
                <button onClick={() => abrir(atual.arquivo, `${s.id} ${s.nome}`)} aria-label={`${s.id} ${s.nome}, ${dizer}`}>
                  <span className="passo-id">{s.id}</span>
                  <span className="passo-nome">{s.nome}</span>
                  <span className="passo-meta">
                    {estado === 'primeira' && <span className="chip forte">{marca}</span>}
                    {s.hashes[0] ? <code title="O commit desta subetapa">{s.hashes[0]}</code> : s.tamanho}
                  </span>
                </button>
              </li>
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
