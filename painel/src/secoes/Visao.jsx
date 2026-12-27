// A visão do produto, no topo do Rumo: a frase, para quem é e as versões V1–V6.

import Md from '../pecas/Md.jsx';
import Icone from '../pecas/Icone.jsx';
import { slug } from '../util.js';

// As ilustrações (geradas no ComfyUI, em public/visao/). Versão sem imagem fica só com cor.
const IMAGENS = new Set(['V1', 'V2', 'V3', 'V4', 'V5', 'V6']);

const SITUACAO = {
  feita: { texto: 'feita', icone: 'ok' },
  parcial: { texto: 'em parte', icone: 'meia' },
  proxima: { texto: 'a seguir', icone: 'proxima' },
  parada: { texto: 'parada', icone: 'pausa' },
  horizonte: { texto: 'horizonte', icone: 'horizonte' },
};
const FUTURO = new Set(['proxima', 'parada', 'horizonte']);

// "V1 e V2" / "V1, V2 e V3"
const juntar = (ids) => (ids.length < 2 ? ids.join('') : `${ids.slice(0, -1).join(', ')} e ${ids.at(-1)}`);

function resumoDasVersoes(versoes) {
  const feitas = versoes.filter((v) => v.situacao === 'feita').map((v) => v.id);
  const parte = versoes.filter((v) => v.situacao === 'parcial').map((v) => v.id);
  const proxima = versoes.find((v) => v.situacao === 'proxima');
  const frases = [];
  if (feitas.length) frases.push(`${juntar(feitas)} ${feitas.length > 1 ? 'estão feitas' : 'está feita'}`);
  if (parte.length) frases.push(`${juntar(parte)} ${parte.length > 1 ? 'começaram' : 'começou'}`);
  let texto = frases.join(', e ');
  if (proxima) texto += `${texto ? '. ' : ''}A próxima é ${proxima.id}, ${proxima.nome.toLowerCase()}`;
  return texto ? `${texto}.` : '';
}

// A etapa do produto que vem a seguir é a que aponta para uma das próximas fases;
// a de agora é a anterior a ela. Sem esse link, nenhuma é marcada.
function etapaDeAgora(produto, proximas) {
  const ancoras = new Set(proximas.map((p) => slug(p.cabecalho)));
  const iProxima = produto.findIndex((e) => [...e.chegaQuando.matchAll(/\]\(#([^)]+)\)/g)].some((m) => ancoras.has(m[1])));
  return iProxima > 0 ? iProxima - 1 : -1;
}

// "2 ou 3 amigos instalam e usam (fase [Mostrar…](#…))" → "2 ou 3 amigos instalam e usam"
const primeiraFrase = (md) =>
  md
    .replace(/\s*\([^()]*\[[^\]]*\]\([^)]*\)\)/g, '')
    .replace(/\[([^\]]+)\]\([^)]*\)/g, '$1')
    .split(/\.\s/)[0]
    .replace(/\.$/, '');

export default function Visao({ roadmap, abrir }) {
  const { visao, produto, versoes, proximas } = roadmap;
  const agoraEtapa = etapaDeAgora(produto, proximas);
  const resumo = resumoDasVersoes(versoes);

  return (
    <section className="visao" aria-labelledby="titulo-visao">
      <div className="abre">
        <div className="abre-imagem" aria-hidden="true">
          <img src="/visao/abertura.webp" alt="" width="1600" height="900" />
          <span className="legenda-ilustracao">ilustração</span>
        </div>
        {visao?.frase && (
          <p className="lema">
            <Md texto={visao.frase} origem="ROADMAP.md" abrir={abrir} inline />
          </p>
        )}
        {produto.length > 0 && (
          <ol className="etapas" aria-label="O caminho do produto">
            {produto.map((e, i) => (
              <li key={e.etapa} className="etapa" data-estado={i === agoraEtapa ? 'agora' : i < agoraEtapa ? 'feita' : 'depois'}>
                <b>
                  {e.paraQuem}
                  {i === agoraEtapa && <span className="aqui">agora</span>}
                </b>
                <span>{primeiraFrase(e.chegaQuando).replace(/^./, (l) => l.toUpperCase())}</span>
              </li>
            ))}
          </ol>
        )}
      </div>

      <div className="visao-cabeca">
        <h2 id="titulo-visao">A visão, da V1 à V6</h2>
        <p>Cada V é uma versão do produto. {resumo}</p>
      </div>

      <ol className="quadro-visao" aria-label="As versões da visão">
        {versoes.map((v, i) => {
          const s = SITUACAO[v.situacao] || SITUACAO.horizonte;
          return (
            <li key={v.id} className="versao" data-s={v.situacao} data-futuro={FUTURO.has(v.situacao)} style={{ '--i': i }}>
              <figure className="versao-imagem" aria-hidden="true">
                {IMAGENS.has(v.id) ? <img src={`/visao/${v.id.toLowerCase()}.webp`} alt="" width="800" height="450" loading="lazy" /> : <span className="sem-imagem" />}
              </figure>
              <span className="versao-id" aria-hidden="true">
                {v.id}
              </span>
              <div className="versao-corpo">
                <span className="selo" data-s={v.situacao}>
                  <Icone nome={s.icone} tamanho={13} /> {s.texto}
                </span>
                <h3>
                  <button onClick={() => abrir('ROADMAP.md', 'As versões da visão')}>
                    <span className="sr">{v.id}: </span>
                    {v.nome}
                  </button>
                </h3>
                <p>{v.oQue}.</p>
                {v.texto && (
                  <p className="versao-fases">
                    <Md texto={v.texto.replace(/\p{L}/u, (l) => l.toUpperCase())} origem="ROADMAP.md" abrir={abrir} inline />
                  </p>
                )}
              </div>
            </li>
          );
        })}
      </ol>

    </section>
  );
}
