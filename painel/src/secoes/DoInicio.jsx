// As notas do "Agora" do Início que não são da fase em andamento nem de fases já feitas.

import Md from '../pecas/Md.jsx';
import Icone from '../pecas/Icone.jsx';
import { noInicio } from '../util.js';

export default function DoInicio({ dados, atual, abrir }) {
  const { inicio, fases } = dados;
  const daFase = atual && noInicio(inicio, atual.arquivo);
  const feitas = new Set(fases.filter((f) => f.situacao === 'feita').map((f) => f.arquivo));
  const notas = inicio.agora.filter((i) => i !== daFase && !feitas.has(i.plano) && !/:(\*\*)?$/.test(i.texto));
  if (!notas.length) return null;
  return (
    <section className="do-inicio" aria-labelledby="titulo-notas">
      <h2 id="titulo-notas">Outras notas do Início</h2>
      <ul>
        {notas.map((item) => (
          <li key={item.texto}>
            <Md texto={item.texto} origem="Início.md" abrir={abrir} inline />
          </li>
        ))}
      </ul>
      <button className="botao" onClick={() => abrir('Início.md', 'Agora')}>
        <Icone nome="docs" /> Abrir o Início
      </button>
    </section>
  );
}
