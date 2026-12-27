// O painel inteiro: a barra de cima, as telas, o leitor, a busca e os avisos ao vivo.

import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { AnimatePresence, MotionConfig, motion } from 'motion/react';
import { useCofre } from './dados.js';
import useEndereco from './endereco.js';
import Icone from './pecas/Icone.jsx';
import Leitor from './pecas/Leitor.jsx';
import Paleta from './pecas/Paleta.jsx';
import Avisos from './pecas/Avisos.jsx';
import Estante from './pecas/Estante.jsx';
import AoVivo from './secoes/AoVivo.jsx';
import Visao from './secoes/Visao.jsx';
import DoInicio from './secoes/DoInicio.jsx';
import FaseAtual from './secoes/FaseAtual.jsx';
import Rumo from './secoes/Rumo.jsx';
import LinhaDoTempo from './secoes/LinhaDoTempo.jsx';
import OQueFalta from './secoes/OQueFalta.jsx';
import Ideias from './secoes/Ideias.jsx';
import Atividade from './secoes/Atividade.jsx';
import Documentos from './secoes/Documentos.jsx';
import { lerPreferencia, salvarPreferencia, tempoRelativo } from './util.js';

const TELAS = [
  { id: 'agora', nome: 'Agora', partes: ['fase'] },
  { id: 'rumo', nome: 'Rumo' },
  { id: 'ideias', nome: 'Ideias' },
  { id: 'leitura', nome: 'Leitura', partes: ['docs', 'falta'] },
  { id: 'historico', nome: 'Histórico', partes: ['tempo', 'atividade'] },
];

// A tela mora no endereço (#rumo). Um endereço antigo (#fase, #docs) leva à tela onde
// aquela parte está hoje; um desconhecido não troca nada.
const telaDe = (id) => TELAS.find((t) => t.id === id || t.partes?.includes(id))?.id;
const pedido = () => decodeURIComponent(window.location.hash.slice(1));

function useTela(pronto) {
  const [tela, setTela] = useState(() => telaDe(pedido()) || TELAS[0].id);
  useEffect(() => {
    const trocar = () => setTela((t) => telaDe(pedido()) || t);
    window.addEventListener('hashchange', trocar);
    return () => window.removeEventListener('hashchange', trocar);
  }, []);
  // Tela nova começa do topo, ou na parte pedida.
  useEffect(() => {
    if (!pronto) return;
    const parte = pedido() !== tela && document.getElementById(pedido());
    if (parte) parte.scrollIntoView({ behavior: 'instant' });
    else window.scrollTo({ top: 0, behavior: 'instant' });
  }, [tela, pronto]);
  return tela;
}

export default function App() {
  const { dados, erro, conexao, mudanca } = useCofre();
  const [tema, setTema] = useState(() => document.documentElement.dataset.theme || 'dark');
  const [movimento, setMovimento] = useState(() => (lerPreferencia('painel-movimento', 'on') === 'off' ? 'off' : 'on'));
  const { leitor, abrir: abrirDoc, fechar: fecharLeitor } = useEndereco(); // { arquivo, ancora, fundo, rolagem }
  const [paleta, setPaleta] = useState(false);
  const [menu, setMenu] = useState(false);
  const [avisos, setAvisos] = useState([]);
  const [recentes, setRecentes] = useState(() => new Set());
  const [novosCommits, setNovosCommits] = useState(() => new Set());
  const [, setRelogio] = useState(0);
  const commitsAntes = useRef(null);
  const tela = useTela(!!dados);

  // tema e movimento ficam no <html> e são lembrados neste navegador
  useEffect(() => {
    document.documentElement.dataset.theme = tema;
    salvarPreferencia('painel-tema', tema);
  }, [tema]);
  useEffect(() => {
    document.documentElement.dataset.motion = movimento;
    salvarPreferencia('painel-movimento', movimento);
  }, [movimento]);

  // "lido há X" se atualiza sozinho
  useEffect(() => {
    const t = setInterval(() => setRelogio((n) => n + 1), 15000);
    return () => clearInterval(t);
  }, []);

  // guarda os commits da primeira leitura, para saber quais chegaram depois
  useEffect(() => {
    if (dados && !commitsAntes.current) commitsAntes.current = new Set(dados.git?.commits.map((c) => c.hash));
  }, [dados]);

  // o cofre mudou: aviso no canto e o que mudou acende por uns segundos
  useEffect(() => {
    if (!mudanca || !dados) return;
    const arquivos = mudanca.mudou.filter((a) => !a.startsWith('('));
    const doGit = mudanca.mudou.includes('(git)');
    const novos = (dados.git?.commits || []).filter((c) => commitsAntes.current && !commitsAntes.current.has(c.hash));
    if (novos.length) {
      novos.forEach((c) => commitsAntes.current.add(c.hash));
      setNovosCommits((s) => new Set([...s, ...novos.map((c) => c.hash)]));
    }
    const lista = [];
    if (arquivos.length) lista.push({ id: `${mudanca.versao}-a`, titulo: arquivos.length === 1 ? 'Documento atualizado' : `${arquivos.length} documentos atualizados`, arquivos });
    if (doGit && novos.length) lista.push({ id: `${mudanca.versao}-g`, titulo: novos.length === 1 ? 'Commit novo' : `${novos.length} commits novos`, arquivos: novos.map((c) => c.assunto) });
    if (!lista.length) return;
    setAvisos((a) => [...a, ...lista].slice(-4));
    setRecentes(new Set(arquivos));
    const t1 = setTimeout(() => setRecentes(new Set()), 3000);
    const t2 = setTimeout(() => setAvisos((a) => a.filter((x) => !lista.some((l) => l.id === x.id))), 6500);
    return () => {
      clearTimeout(t1);
      clearTimeout(t2);
    };
  }, [mudanca]); // eslint-disable-line react-hooks/exhaustive-deps

  const mudou = useCallback((arquivo) => recentes.has(arquivo), [recentes]);

  // Só abre o que o painel leu; o resto vira um aviso (a página nunca fica travada).
  const docs = dados?.docs;
  const avisarFora = useCallback((arquivo) => {
    const id = `fora-${Date.now()}`;
    setAvisos((a) => [...a, { id, titulo: 'Este link não abre no painel', arquivos: [arquivo ? `${arquivo} não está entre os documentos lidos.` : 'Ele aponta para fora de docs/.'] }].slice(-4));
    setTimeout(() => setAvisos((a) => a.filter((x) => x.id !== id)), 6500);
  }, []);
  const abrir = useCallback(
    (arquivo, ancora = '') => {
      if (!docs?.some((d) => d.arquivo === arquivo)) return avisarFora(arquivo);
      setPaleta(false);
      setMenu(false);
      abrirDoc(arquivo, ancora);
    },
    [docs, abrirDoc, avisarFora],
  );
  // O endereço pode apontar para um documento que não existe (ou que sumiu agora).
  const perdido = !!(docs && leitor && !docs.some((d) => d.arquivo === leitor.arquivo));
  useEffect(() => {
    if (!perdido) return;
    avisarFora(leitor.arquivo);
    fecharLeitor();
  }, [perdido]); // eslint-disable-line react-hooks/exhaustive-deps
  const fecharPaleta = useCallback(() => setPaleta(false), []);

  // Ctrl+K (ou /) abre a busca; Esc fecha o menu do celular
  useEffect(() => {
    const tecla = (e) => {
      const digitando = /input|textarea|select/i.test(document.activeElement?.tagName || '');
      if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'k') {
        e.preventDefault();
        setPaleta((p) => !p);
      } else if (e.key === '/' && !digitando && !leitor) {
        e.preventDefault();
        setPaleta(true);
      } else if (e.key === 'Escape') {
        setMenu(false);
      }
    };
    window.addEventListener('keydown', tecla);
    return () => window.removeEventListener('keydown', tecla);
  }, [leitor]);

  const atual = useMemo(() => dados?.fases.find((f) => f.arquivo === dados.faseAtual) || null, [dados]);
  const docAberto = leitor && dados ? dados.docs.find((d) => d.arquivo === leitor.arquivo) : null;
  const dialogoAberto = !!(docAberto || paleta);

  if (!dados) {
    return (
      <div className="carregando" role="status">
        <img src="/logo.png" alt="" />
        <p>{erro ? `Não consegui ler o cofre (${erro}). Confira se o Docker está aberto; o painel tenta de novo sozinho.` : 'Abrindo o cofre…'}</p>
      </div>
    );
  }

  const textoConexao =
    conexao === 'ao-vivo' ? (
      <>
        <b>Ao vivo</b>
        <span className="some-estreito"> · lido {tempoRelativo(dados.geradoEm)}</span>
      </>
    ) : conexao === 'offline' ? (
      <>
        <b>Sem conexão</b>
        <span className="some-estreito"> · tentando de novo</span>
      </>
    ) : (
      <>Conectando…</>
    );

  const itensNav = (id) => (
    <ul className="nav">
      {TELAS.map((t) => (
        <li key={t.id}>
          <a href={`#${t.id}`} aria-current={tela === t.id ? 'page' : undefined} onClick={() => setMenu(false)}>
            {t.nome}
            {tela === t.id && <motion.span className="marcador" layoutId={id} transition={{ type: 'spring', stiffness: 460, damping: 40 }} />}
          </a>
        </li>
      ))}
    </ul>
  );

  return (
    <MotionConfig reducedMotion={movimento === 'off' ? 'always' : 'user'}>
      <a className="pular" href="#conteudo" inert={dialogoAberto} onClick={(e) => (e.preventDefault(), document.getElementById('conteudo').focus())}>
        Pular para o conteúdo
      </a>
      <header className="topo" inert={dialogoAberto}>
        <div className="topo-dentro">
          <a className="marca" href="#agora" onClick={() => setMenu(false)}>
            <img src="/simbolo.svg" alt="" width="28" height="28" />
            <span>Game Hub</span>
          </a>
          <nav className="nav-larga" aria-label="Telas do painel">
            {itensNav('marcador-nav')}
          </nav>
          <div className="ferramentas">
            <button className="busca" data-dica="Buscar nos documentos" onClick={() => setPaleta(true)} aria-label="Buscar nos documentos (Ctrl+K)">
              <Icone nome="busca" />
              <span className="busca-texto">Buscar</span>
              <kbd>Ctrl K</kbd>
            </button>
            <button
              className="botao-icone"
              onClick={() => setTema((t) => (t === 'dark' ? 'light' : 'dark'))}
              aria-label={tema === 'dark' ? 'Usar o tema claro' : 'Usar o tema escuro'}
              data-dica={tema === 'dark' ? 'Tema claro' : 'Tema escuro'}
            >
              <AnimatePresence mode="wait" initial={false}>
                <motion.span key={tema} style={{ display: 'grid' }} initial={{ rotate: -90, opacity: 0 }} animate={{ rotate: 0, opacity: 1 }} exit={{ rotate: 90, opacity: 0 }} transition={{ duration: 0.2 }}>
                  <Icone nome={tema === 'dark' ? 'sol' : 'lua'} />
                </motion.span>
              </AnimatePresence>
            </button>
            <button
              className="botao-icone"
              onClick={() => setMovimento((m) => (m === 'on' ? 'off' : 'on'))}
              aria-pressed={movimento === 'off'}
              aria-label={movimento === 'on' ? 'Desligar as animações' : 'Ligar as animações'}
              data-dica={movimento === 'on' ? 'Desligar as animações' : 'Ligar as animações'}
            >
              <Icone nome={movimento === 'on' ? 'movimento' : 'parado'} />
            </button>
            <div className="ao-vivo" role="status" data-estado={conexao}>
              <span className="pulso" data-estado={conexao} aria-hidden="true" />
              <span>{textoConexao}</span>
            </div>
            <button className="botao-icone menu-botao" onClick={() => setMenu((m) => !m)} aria-label="Telas" aria-expanded={menu} aria-controls="menu-movel">
              <Icone nome={menu ? 'fechar' : 'menu'} />
            </button>
          </div>
        </div>
        <AnimatePresence>
          {menu && (
            <motion.nav
              id="menu-movel"
              className="menu-movel"
              aria-label="Telas do painel"
              initial={{ opacity: 0, y: -8 }}
              animate={{ opacity: 1, y: 0 }}
              exit={{ opacity: 0, y: -8, transition: { duration: 0.12 } }}
              transition={{ duration: 0.22, ease: [0.16, 1, 0.3, 1] }}
            >
              {itensNav('marcador-movel')}
            </motion.nav>
          )}
        </AnimatePresence>
      </header>

      <main className="conteudo" id="conteudo" tabIndex={-1} inert={dialogoAberto}>
        <h1 className="sr">{TELAS.find((t) => t.id === tela).nome}</h1>
        {tela === 'agora' && (
          <>
            <section className="agora" aria-label="A fase em andamento">
              <Estante dados={dados} atual={atual} abrir={abrir} />
              <AoVivo dados={dados} atual={atual} abrir={abrir} mudou={mudou} />
            </section>
            <FaseAtual atual={atual} inicio={dados.inicio} abrir={abrir} mudou={mudou} />
            <DoInicio dados={dados} atual={atual} abrir={abrir} />
          </>
        )}
        {tela === 'rumo' && (
          <>
            <Visao roadmap={dados.roadmap} abrir={abrir} />
            <Rumo roadmap={dados.roadmap} fases={dados.fases} inicio={dados.inicio} atual={atual} abrir={abrir} />
          </>
        )}
        {tela === 'ideias' && <Ideias ideias={dados.ideias} abrir={abrir} mudou={mudou} />}
        {tela === 'leitura' && (
          <>
            <Documentos docs={dados.docs} atual={atual} abrir={abrir} mudou={mudou} />
            <OQueFalta tarefas={dados.tarefas} docs={dados.docs} atual={atual} abrir={abrir} mudou={mudou} />
          </>
        )}
        {tela === 'historico' && (
          <>
            <LinhaDoTempo inicio={dados.inicio} atual={atual} fases={dados.fases} abrir={abrir} />
            <Atividade git={dados.git} novos={novosCommits} />
          </>
        )}
        <footer className="rodape">
          <img src="/simbolo.svg" alt="" width="20" height="20" />
          <span>
            Game Hub · o cofre do projeto, lido de <code>docs/</code> e do git. O painel só lê.
          </span>
        </footer>
      </main>

      <AnimatePresence>
        {leitor && docAberto && <Leitor key="leitor" doc={docAberto} pedido={leitor} abrir={abrir} fechar={fecharLeitor} />}
      </AnimatePresence>
      <AnimatePresence>{paleta && <Paleta key="paleta" docs={dados.docs} abrir={abrir} fechar={fecharPaleta} />}</AnimatePresence>
      <Avisos avisos={avisos} abrir={abrir} />
    </MotionConfig>
  );
}
