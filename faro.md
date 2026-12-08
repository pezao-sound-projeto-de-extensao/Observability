# O que o Faro mede no frontend

O [Grafana Faro](https://grafana.com/oss/faro/) é um script que roda no navegador de quem usa o site. Ele mede como a página se comporta para o usuário de verdade e manda tudo para o Alloy (`/collect` no ALB), que encaminha:

- **logs** (medições, eventos, erros) → Loki, com `service="frontend"`;
- **traces** das requisições feitas pelo front → Tempo.

O backend só enxerga o que chega até ele. O Faro mostra o lado de quem está na frente da tela: se a página demorou a aparecer, se os elementos pularam, se o clique não fez nada.

> O k6 não executa JavaScript, então não gera dados no Faro. Só um navegador de verdade gera.

---

## Web Vitals

São as métricas que o Google usa para dizer se uma página é "boa de usar". O Faro manda cada uma como uma linha `kind=measurement type=web-vitals`.

| Métrica | O que mede | Bom | Ruim |
|---|---|---|---|
| **CLS** — Cumulative Layout Shift | O quanto os elementos pulam na tela enquanto a página carrega | ≤ 0,1 | > 0,25 |
| **LCP** — Largest Contentful Paint | Tempo até o maior elemento visível aparecer | ≤ 2,5 s | > 4 s |
| **INP** — Interaction to Next Paint | Tempo entre o clique/tecla e a tela reagir | ≤ 200 ms | > 500 ms |
| **FCP** — First Contentful Paint | Tempo até aparecer qualquer coisa (fim da tela branca) | ≤ 1,8 s | > 3 s |
| **TTFB** — Time to First Byte | Tempo até o servidor começar a responder | ≤ 800 ms | > 1,8 s |

### CLS: "quanto os elementos se mexem"

Exemplo clássico: você vai clicar num botão, uma imagem termina de carregar acima dele, o botão desce e você clica no lugar errado. O CLS soma esses deslocamentos inesperados. É uma nota sem unidade: 0 significa que nada se mexeu.

O Faro também informa **qual elemento** se deslocou mais (`context_largest_shift_target`) e quando (`largest_shift_time`). Exemplo real do lab:

```
cls=0.000027 context_largest_shift_target=p.mt-1.5.text-sm.text-white/60 context_rating=good
```

Ou seja: na tela de login, um `<p>` se mexeu, mas tão pouco que é irrelevante.

Causas comuns de CLS alto: imagem sem `width`/`height`, fonte web que troca na hora (FOUT), banner ou skeleton com altura diferente do conteúdo final.

### LCP: "a página carregou"

Mede quanto tempo até aparecer o maior elemento da tela (um título, uma imagem de destaque). É a sensação de "carregou". O Faro informa o elemento (`context_element`) e quebra o tempo em partes, entre elas `time_to_first_byte` e `element_render_delay`. Exemplo real:

```
lcp=936 context_element=h1.font-extrabold... time_to_first_byte=189.1 element_render_delay=746.9
```

O servidor respondeu em 189 ms, e a maior parte do tempo (747 ms) foi o navegador renderizando o `<h1>`. Nesse caso, o gargalo está no front, não no backend.

### INP: "o site está travado?"

Depois de um clique ou de uma tecla, quanto tempo até a tela mostrar alguma reação. O Faro quebra em `input_delay` (o navegador ocupado antes de tratar o clique), `processing_duration` (o JavaScript do handler) e `presentation_delay` (desenhar o resultado). Também informa o elemento clicado (`context_interaction_target`).

### FCP e TTFB

- **TTFB** é o tempo de rede + ALB + nginx até o primeiro byte. Se estiver alto, o problema está antes do front.
- **FCP** é quando a tela deixa de estar branca. Fica entre o TTFB e o LCP.

---

## p75 e a nota good / needs-improvement / poor

**p75** é o valor que 75% das visitas ficaram abaixo. É o padrão do Google para Web Vitals, porque a média esconde quem teve uma experiência ruim: 9 visitas rápidas e uma péssima dão uma média "ok".

O Faro já classifica cada medição em `context_rating` (`good`, `needs-improvement` ou `poor`), usando as faixas da tabela acima. Com isso dá para dizer, por exemplo, "92% das visitas ao `/itens` tiveram LCP bom".

---

## Frustração (dead clicks)

O Faro registra cliques em elementos que parecem clicáveis mas não fazem nada:

```
kind=event event_name=faro.frustration.dead_click event_data_target=div event_data_clientX=755 event_data_clientY=98 page_url=.../login
```

Vem com a página, o elemento e a posição do clique. Muitos dead clicks no mesmo lugar indicam um ponto confuso da interface: um card que parece botão, um ícone sem ação, um link quebrado.

---

## Erros e requisições vistos pelo front

- **Erros de JavaScript** (`kind=exception`): falhas que acontecem só no navegador do usuário e que o backend nunca vê.
- **Requisições HTTP** (`event_name=faro.tracing.xml-http-request` / `fetch`): cada chamada à API com método, URL, status e duração, do ponto de vista do navegador. Um 400 no `/api/auth/login`, por exemplo, é alguém errando a senha ou o front mandando algo inválido.

Como o Faro também gera traces, cada requisição tem um `trace_id`. Isso permite seguir uma requisição lenta de ponta a ponta no Tempo:

```
navegador (fetch) → nginx → backend (controller → service → repository) → SELECT no RDS
```

---

## Sessões e page views

Cada linha traz `session_id` e `page_url`. Com isso dá para contar quantas sessões houve e quais páginas são mais acessadas. Esse número dá contexto às outras métricas: um CLS ruim numa página que ninguém abre importa menos que um CLS médio na página principal.

---

## Onde os dados ficam

Tudo está no Loki, no formato `logfmt`:

```logql
{service="frontend"} | logfmt | kind="measurement" | type="web-vitals"   # Web Vitals
{service="frontend"} | logfmt | kind="event"                             # dead clicks, requisições
{service="frontend"} | logfmt | kind="exception"                         # erros de JS
```

Exemplo, p75 do LCP por página:

```logql
quantile_over_time(0.75,
  {service="frontend"} | logfmt | kind="measurement" | lcp != "" | unwrap lcp [5m]
) by (page_url)
```
