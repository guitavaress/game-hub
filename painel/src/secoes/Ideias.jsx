// As ideias, em lista para ler, separadas por estágio e com filtro por versão.
// Ideia não é tarefa: só vira trabalho quando entra no ROADMAP como fase.

import { useMemo, useState } from 'react';
import { LayoutGroup, motion } from 'motion/react';
import Md from '../pecas/Md.jsx';
import { dataCurta } from '../util.js';

const ESTAGIOS = [
  { id: 'madura', nome: 'Maduras', nota: 'Prontas para virar fase.' },
  { id: 'crua', nome: 'Cruas', nota: 'Ainda sendo pensadas.' },
  { id: 'virou-fase', nome: 'Viraram fase', nota: 'Já entraram no ROADMAP.' },
  { id: 'descartada', nome: 'Descartadas', nota: 'Ficam como registro.' },
];
const CUSTO = { P: 'custo pequeno', M: 'custo médio', G: 'custo grande' };
// O resumo vai numa linha só: a lista que vem depois do texto fica para a nota aberta.
const semLista = (md) => md.split(/\n\s*(?:[-*]|\d+\.) /)[0].replace(/:$/, '.');

export default function Ideias({ ideias, abrir, mudou }) {
  const [versao, setVersao] = useState('todas');
  const versoes = useMemo(() => ['todas', ...[...new Set(ideias.map((i) => i.versao).filter(Boolean))].sort()], [ideias]);
  const visiveis = ideias.filter((i) => versao === 'todas' || i.versao === versao);

  return (
    <section id="ideias" className="secao" aria-labelledby="titulo-ideias">
      <div className="secao-cabeca">
        <div>
          <h2 id="titulo-ideias">Ideias</h2>
          <p>A caixa de entrada. Uma ideia nova vai para a pasta ideias/, com o modelo "ideia" do Obsidian.</p>
        </div>
        {versoes.length > 2 && (
          <LayoutGroup id="filtro-ideias">
            <div className="abas" role="group" aria-label="Filtrar por versão">
              {versoes.map((v) => (
                <button key={v} aria-pressed={versao === v} onClick={() => setVersao(v)}>
                  {versao === v && <motion.i className="fundo-aba" layoutId="aba-ideias" transition={{ type: 'spring', stiffness: 500, damping: 38 }} />}
                  <span>{v === 'todas' ? 'Todas' : v}</span>
                </button>
              ))}
            </div>
          </LayoutGroup>
        )}
      </div>

      {ESTAGIOS.map((e) => {
        const lista = visiveis.filter((i) => i.status === e.id).sort((a, b) => b.data.localeCompare(a.data));
        if (!lista.length) return null;
        return (
          <div key={e.id} className="estagio">
            <div>
              <h3>
                {e.nome} <span className="num">{lista.length}</span>
              </h3>
              <p>{e.nota}</p>
            </div>
            <ul>
              {lista.map((i) => (
                <li key={i.arquivo}>
                  <button className={mudou(i.arquivo) ? 'mudou' : ''} onClick={() => abrir(i.arquivo)}>
                    <b>{i.titulo}</b>
                    {i.resumo && <Md texto={semLista(i.resumo)} origem={i.arquivo} abrir={abrir} inline semLinks />}
                    <small>{[i.versao, CUSTO[i.custo] || i.custo, i.data && dataCurta(i.data)].filter(Boolean).join(', ')}</small>
                  </button>
                </li>
              ))}
            </ul>
          </div>
        );
      })}
    </section>
  );
}
