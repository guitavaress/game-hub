// A abertura. Primeiro, quanto o projeto andou: a fase em andamento (com o "Agora" e o
// "Espera você" do Início) e a régua com todas as fases. Depois a visão (V1–V6), as
// próximas fases, o caminho do produto e o ritmo de commits.

import { useMemo } from 'react';
import Contador from '../pecas/Contador.jsx';
import Md from '../pecas/Md.jsx';
import Icone from '../pecas/Icone.jsx';
import { emAberto, jaComecou, noInicio, notaNoInicio, rotuloNoInicio, slug } from '../util.js';

// As ilustrações (geradas no ComfyUI, em public/visao/). Versão sem imagem fica só com cor.
const IMAGENS = new Set(['V1', 'V2', 'V3', 'V4', 'V5', 'V6']);

export const SITUACAO = {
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

// O nome curto de uma barra da linha do tempo, para a régua: "26", "1–6", "Linux", "v2".
function rotuloDaFase(g) {
  if (g.fase) return g.fase;
  const varias = g.nome.match(/^Fases\s+(\d+)\s+a\s+(\d+)/i);
  return varias ? `${varias[1]}–${varias[2]}` : g.nome.split(' ').at(-1);
}
const ESTADO_FASE = { feita: 'feita', andamento: 'em andamento', futura: 'sem data' };

const DIA = 864e5;
const isoLocal = (d) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
const diaCurto = (d) => d.toLocaleDateString('pt-BR', { day: 'numeric', month: 'short' }).replace('.', '');

export default function Agora({ dados, atual, abrir, mudou }) {
  const { roadmap, fases, git } = dados;
  const { visao, produto, versoes, proximas } = roadmap;
  const agoraEtapa = etapaDeAgora(produto, proximas);
  const resumo = resumoDasVersoes(versoes);

  const validas = atual ? atual.subetapas.filter((s) => !s.riscada) : [];
  const iProxima = validas.findIndex((s) => !s.feita);
  const proxima = iProxima >= 0 ? validas[iProxima] : null;

  // as próximas fases do ROADMAP, sem as que já começaram
  const seguintes = useMemo(() => {
    return emAberto(proximas)
      .map((p) => ({ ...p, plano: p.fase ? fases.find((f) => f.numero === p.fase) : null }))
      .filter((p) => p.fase !== atual?.numero && !jaComecou(dados.inicio, p.fase));
  }, [proximas, fases, atual, dados.inicio]);

  // commits por dia nos últimos 30 dias (hoje incluído)
  const ritmo = useMemo(() => {
    const porDia = git?.porDia || {};
    const hoje = new Date();
    hoje.setHours(12, 0, 0, 0);
    const dias = Array.from({ length: 30 }, (_, i) => {
      const d = new Date(hoje.getTime() - (29 - i) * DIA);
      return { d, n: porDia[isoLocal(d)] || 0 };
    });
    const total = dias.reduce((s, x) => s + x.n, 0);
    const maior = Math.max(1, ...dias.map((x) => x.n));
    return { dias, total, maior };
  }, [git]);

  const comPlano = fases.filter((f) => f.ehFase);
  const feitasTodas = comPlano.reduce((s, f) => s + f.feitas, 0);
  const totalTodas = comPlano.reduce((s, f) => s + f.total, 0);
  const semPlano = seguintes.filter((p) => !p.plano).length;

  // O que o Início diz da fase em andamento, e as notas que não são de fases já feitas.
  const doInicio = atual && noInicio(dados.inicio, atual.arquivo);
  const nota = (rotulo) => atual && notaNoInicio(dados.inicio, atual.arquivo, rotulo);
  const notas = [
    ['Agora', nota('agora')],
    ['Espera você', nota('espera você')],
  ].filter(([, texto]) => texto);
  const feitas = new Set(fases.filter((f) => f.situacao === 'feita').map((f) => f.arquivo));
  const outrasNotas = dados.inicio.agora.filter((i) => i !== doInicio && !feitas.has(i.plano) && !/:(\*\*)?$/.test(i.texto));

  const { gantt } = dados.inicio;
  const planoDe = (g) => g.fase && fases.find((f) => f.numero === g.fase);
  // "feita", "sem data", "em andamento" ou, noutra fase já começada, o que o Início diz dela
  const estadoDe = (g) => {
    const plano = planoDe(g);
    const escrito = g.estado === 'andamento' && plano && plano !== atual ? rotuloNoInicio(dados.inicio, plano.arquivo).toLowerCase() : '';
    return escrito || ESTADO_FASE[g.estado];
  };
  const emCurso = gantt
    .filter((g) => g.estado === 'andamento')
    .sort((a, b) => (planoDe(b) === atual) - (planoDe(a) === atual))
    .map((g) => `a ${rotuloDaFase(g)} (${estadoDe(g)})`);

  return (
    <section id="agora" className="agora" aria-labelledby="titulo-agora">
      <div className="abre">
        <div className="abre-imagem" aria-hidden="true">
          <img src="/visao/abertura.webp" alt="" width="1600" height="900" fetchPriority="high" />
          <span className="legenda-ilustracao">ilustração</span>
        </div>
        <div className="abre-texto">
          <h1 id="titulo-agora">Game Hub</h1>
          {visao?.frase && (
            <p className="lema">
              <Md texto={visao.frase.replace(/^O Game Hub é (\*\*)?um/, '$1Um')} origem="ROADMAP.md" abrir={abrir} inline />
            </p>
          )}

          {atual ? (
            <div className={`em-andamento ${mudou(atual.arquivo) ? 'mudou' : ''}`}>
              <h2 className="ea-nome">
                <button onClick={() => abrir(atual.arquivo)}>
                  <span className="ea-num num">
                    <span className="sr">Fase </span>
                    {atual.numero}
                  </span>
                  <span>
                    {atual.nome}
                    <small>
                      Fase em andamento: <b className="num">{atual.feitas} de {atual.total}</b> subetapas prontas
                    </small>
                  </span>
                </button>
              </h2>
              <div className="regua" role="img" aria-label={`${atual.feitas} de ${atual.total} subetapas prontas`}>
                {validas.map((s, k) => (
                  <i key={s.id + k} data-feita={s.feita} title={`${s.id} ${s.nome}: ${s.feita ? 'pronta' : 'em aberto'}`} />
                ))}
              </div>
              {notas.length > 0 && (
                <dl className="ea-notas">
                  {notas.map(([rotulo, texto]) => (
                    <div key={rotulo}>
                      <dt>{rotulo}</dt>
                      <dd>
                        <Md texto={texto.charAt(0).toUpperCase() + texto.slice(1)} origem="Início.md" abrir={abrir} inline />
                      </dd>
                    </div>
                  ))}
                </dl>
              )}
              {proxima && (
                <button className="botao-claro" onClick={() => abrir(atual.arquivo, `${proxima.id} ${proxima.nome}`)}>
                  <span>
                    <small>Primeira em aberto na ordem do plano</small>
                    <b>
                      <span className="num">{proxima.id}</span> {proxima.nome}
                    </b>
                  </span>
                  <Icone nome="proxima" />
                </button>
              )}
            </div>
          ) : (
            <p className="resumo-visao">Nenhuma fase em andamento nos planos.</p>
          )}
        </div>
      </div>

      {gantt.length > 0 && (
        <div className="caminho">
          <div className="caminho-cabeca">
            <h2>Todas as fases</h2>
            <p>
              Uma fase é uma entrega do projeto, dividida em subetapas. <span className="num">{feitasTodas}</span> de <span className="num">{totalTodas}</span> subetapas prontas nas fases com plano
              {semPlano > 0 && <>; {semPlano === 1 ? 'uma fase do ROADMAP ainda não tem plano' : `${semPlano} fases do ROADMAP ainda não têm plano`}</>}.
              {emCurso.length > 0 && ` No traço mais forte, ${juntar(emCurso)}.`}
            </p>
          </div>
          <ol style={{ '--n': gantt.length }}>
            {gantt.map((g) => {
              const plano = planoDe(g);
              const descricao = `${g.nome}: ${estadoDe(g)}`;
              return (
                <li key={g.id || g.nome} data-e={g.estado} data-atual={!!atual && plano === atual}>
                  <button title={descricao} aria-label={descricao} onClick={() => (plano ? abrir(plano.arquivo) : abrir('Início.md', 'Linha do tempo'))}>
                    <i aria-hidden="true" />
                    <span className="num" aria-hidden="true">
                      {g.estado === 'futura' ? 'depois' : rotuloDaFase(g)}
                    </span>
                  </button>
                </li>
              );
            })}
          </ol>
        </div>
      )}

      <div className="visao-cabeca">
        <h2>A visão, da V1 à V6</h2>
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

      <div className="faixa">
        <div className="faixa-bloco">
          <h2>Depois desta</h2>
          {seguintes.length ? (
            <div className="seguinte">
              <b>{seguintes[0].titulo}</b>
              <small>{seguintes[0].plano ? `Fase ${seguintes[0].fase}, já tem plano` : 'sem plano ainda'}</small>
              <a href="#rumo">{seguintes.length > 1 ? `Ver no Rumo, com mais ${seguintes.length - 1}` : 'Ver no Rumo'}</a>
            </div>
          ) : (
            <p className="vazio">O ROADMAP não lista próximas fases.</p>
          )}
        </div>

        {produto.length > 0 && (
          <div className="faixa-bloco">
            <h2>Para quem é</h2>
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
          </div>
        )}

        <div className="faixa-bloco">
          <h2>
            <Contador valor={ritmo.total} /> commits em 30 dias
          </h2>
          <div className="ritmo" role="img" aria-label={`Commits por dia nos últimos 30 dias: ${ritmo.total} no total`}>
            {ritmo.dias.map((x) => (
              <i key={x.d.getTime()} style={{ '--h': x.n ? Math.max(6, (x.n / ritmo.maior) * 100) : 0 }} data-zero={!x.n} title={`${diaCurto(x.d)}: ${x.n} commit${x.n === 1 ? '' : 's'}`} />
            ))}
          </div>
          <div className="ritmo-eixo" aria-hidden="true">
            <span>{diaCurto(ritmo.dias[0].d)}</span>
            <span>{diaCurto(ritmo.dias[15].d)}</span>
            <span>hoje</span>
          </div>
        </div>
      </div>

      {outrasNotas.length > 0 && (
        <div className="do-inicio">
          <div>
            <h2>Outras notas do Início</h2>
            <p>As fases já feitas estão na linha do tempo.</p>
          </div>
          <ul>
            {outrasNotas.map((item) => (
              <li key={item.texto}>
                <Md texto={item.texto} origem="Início.md" abrir={abrir} inline />
              </li>
            ))}
          </ul>
          <button className="botao" onClick={() => abrir('Início.md', 'Agora')}>
            <Icone nome="docs" /> Abrir o Início
          </button>
        </div>
      )}
    </section>
  );
}
