// "Neste documento": mostra em que título você está e leva a qualquer outro.
// Fica fora do texto que rola, e só aparece quando há títulos para escolher.

import { useEffect, useRef, useState } from 'react';
import Icone from './Icone.jsx';

const TITULOS = 'h2, h3';

export default function Indice({ corpo, doc }) {
  const caixa = useRef(null);
  const [titulos, setTitulos] = useState([]);
  const [aqui, setAqui] = useState(-1);

  useEffect(() => {
    const el = corpo.current;
    const nos = [...el.querySelectorAll(TITULOS)];
    setTitulos(nos.map((n) => ({ texto: n.textContent, sub: n.matches('h3') })));
    const ver = () => {
      const topo = el.getBoundingClientRect().top + 48;
      setAqui(nos.findLastIndex((n) => n.getBoundingClientRect().top <= topo));
    };
    ver();
    el.addEventListener('scroll', ver, { passive: true });
    return () => el.removeEventListener('scroll', ver);
  }, [corpo, doc.arquivo, doc.texto]);

  // Clique fora fecha a lista.
  useEffect(() => {
    const fora = (e) => {
      if (caixa.current && !caixa.current.contains(e.target)) caixa.current.open = false;
    };
    document.addEventListener('pointerdown', fora);
    return () => document.removeEventListener('pointerdown', fora);
  }, []);

  if (titulos.length < 3) return null;

  const ir = (i) => {
    const alvo = corpo.current.querySelectorAll(TITULOS)[i];
    caixa.current.open = false;
    alvo.tabIndex = -1;
    alvo.focus({ preventScroll: true });
    alvo.scrollIntoView({ block: 'start' });
  };

  return (
    <details className="indice" ref={caixa}>
      <summary>
        <span className="indice-rotulo">Neste documento</span>
        <b>{titulos[aqui]?.texto || 'Começo'}</b>
        <Icone nome="seta" tamanho={16} />
      </summary>
      <ol>
        {titulos.map((t, i) => (
          <li key={i} data-sub={t.sub}>
            <button onClick={() => ir(i)} aria-current={i === aqui ? 'true' : undefined}>
              {t.texto}
            </button>
          </li>
        ))}
      </ol>
    </details>
  );
}
