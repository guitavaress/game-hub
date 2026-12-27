// Busca os dados do cofre e escuta o canal "ao vivo".
// Quando o servidor avisa que um .md mudou, busca de novo e conta o que mudou.

import { useEffect, useRef, useState, useCallback } from 'react';

export function useCofre() {
  const [dados, setDados] = useState(null);
  const [erro, setErro] = useState(null);
  const [conexao, setConexao] = useState('conectando'); // conectando | ao-vivo | offline
  const [mudanca, setMudanca] = useState(null); // { versao, mudou: [...] }
  const versaoRef = useRef(0);

  const buscar = useCallback(async () => {
    try {
      const r = await fetch('/api/painel', { cache: 'no-store' });
      if (!r.ok) throw new Error(`HTTP ${r.status}`);
      const d = await r.json();
      setDados(d);
      setErro(null);
      return d;
    } catch (e) {
      setErro(e.message);
      return null;
    }
  }, []);

  useEffect(() => {
    let fonte;
    let tentativa;
    const escutar = () => {
      fonte = new EventSource('/api/eventos');
      fonte.addEventListener('ola', async (e) => {
        setConexao('ao-vivo');
        // Reconectou depois de uma queda, ou a primeira leitura falhou: atualiza.
        const { versao } = JSON.parse(e.data);
        if (versao !== versaoRef.current) {
          const d = await buscar();
          if (d) versaoRef.current = d.versao;
        }
      });
      fonte.addEventListener('mudou', async (e) => {
        const ev = JSON.parse(e.data);
        const d = await buscar();
        if (d) {
          versaoRef.current = d.versao;
          setMudanca({ versao: ev.versao, mudou: ev.mudou, quando: Date.now() });
        }
      });
      fonte.onerror = () => {
        setConexao('offline');
        // O navegador tenta de novo sozinho, menos quando desiste de vez (CLOSED).
        if (fonte.readyState === EventSource.CLOSED) {
          clearTimeout(tentativa);
          tentativa = setTimeout(escutar, 3000);
        }
      };
    };
    // Primeiro os dados, depois o canal: assim a abertura lê o cofre uma vez só.
    let vivo = true;
    buscar().then((d) => {
      if (!vivo) return;
      if (d) versaoRef.current = d.versao;
      escutar();
    });
    return () => {
      vivo = false;
      clearTimeout(tentativa);
      fonte?.close();
    };
  }, [buscar]);

  return { dados, erro, conexao, mudanca };
}
