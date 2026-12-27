// O documento aberto mora no endereço (?doc=plans/fase-26.md&trecho=26.10…): recarregar
// mantém o lugar, e o "voltar" do navegador volta de documento em documento.

import { useCallback, useEffect, useRef, useState } from 'react';

const fundo = () => window.history.state?.fundo || 0; // quantos documentos há até a página
const semDoc = () => window.location.pathname + window.location.hash;

function ler() {
  const p = new URLSearchParams(window.location.search);
  const arquivo = p.get('doc');
  return arquivo ? { arquivo, ancora: p.get('trecho') || '', fundo: fundo(), rolagem: window.history.state?.rolagem } : null;
}

export default function useEndereco() {
  const [leitor, setLeitor] = useState(null);
  const saindo = useRef(false);

  useEffect(() => {
    // Chegou direto num documento: põe a página por baixo, para o "fechar" ter aonde ir.
    if (ler() && !fundo()) {
      const url = window.location.href;
      window.history.replaceState(null, '', semDoc());
      window.history.pushState({ fundo: 1 }, '', url);
    }
    const voltou = () => {
      saindo.current = false;
      setLeitor(ler());
    };
    voltou();
    window.addEventListener('popstate', voltou);
    return () => window.removeEventListener('popstate', voltou);
  }, []);

  const abrir = useCallback((arquivo, ancora = '') => {
    const rolagem = document.querySelector('.leitor-corpo')?.scrollTop;
    if (fundo()) window.history.replaceState({ ...window.history.state, rolagem }, '');
    const p = new URLSearchParams({ doc: arquivo });
    if (ancora) p.set('trecho', ancora);
    window.history.pushState({ fundo: fundo() + 1 }, '', `${window.location.pathname}?${p}${window.location.hash}`);
    setLeitor(ler());
  }, []);

  const fechar = useCallback(() => {
    if (saindo.current || !fundo()) return;
    saindo.current = true;
    setLeitor(null);
    window.history.go(-fundo());
  }, []);

  return { leitor, abrir, fechar };
}
