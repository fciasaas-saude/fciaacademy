---
description: Auditoria completa pós-deploy (Build, RLS, Asaas Hub, Mobile e Keep-Alive)
---

# Workflow: Auditar Deploy FCIA

Execute esta checklist sempre que concluir um deploy em produção na Vercel ou alteração de banco no Supabase externo:

1. **Typecheck e Build Local**
   - Rode `npx tsc --noEmit` e `npm run build` sem erros.
   - Confirme no `git status` que nenhum `.env`, `*dump*.json` ou backup temporário está rastreado ou em stage.

2. **Saúde da Produção & Rotas**
   - Verifique `HTTP 200` na URL principal (`https://fciaacademy.vercel.app`), `/cursos`, `/sitemap.xml` e ausência de erros 5xx.
   - Em mobile (`360px–390px`), valide navbar CTA com `whitespace-nowrap`, alinhamento de preços (`tabular-nums`), safe-area inferior (`pb-24` / `env(safe-area-inset-bottom)`) e botões flutuantes em `bottom-20`.

3. **Segurança Supabase & RLS**
   - Confirme que todas as tabelas do schema `public` em `byuyroyyzuwiqgoqzucu` possuem `ENABLE` e `FORCE ROW LEVEL SECURITY` ativos.
   - Confirme que buckets privados (`avatars`, `certificates`, `course-assets`, `course-videos`) não possuem policies de leitura anônima ampla.

4. **Hub Asaas (`fcia-webhook-hub`)**
   - Consulte `GET https://fcia-webhook-hub.vercel.app/api/health` e confirme `"key":"academy","configured":true`.
   - Valide `POST https://fciaacademy.vercel.app/api/public/webhooks/asaas` (`401` sem token, `200` idempotente com token pareado).

5. **Monitoramento & Vault**
   - Confirme entrada ativa em `fcia-keep-alive` (`SUPABASE_ACADEMY_TARGET` + RPCs `keep_alive()` e `zord_telemetry()`).
   - Atualize `_Obsidian-Vault/Projetos/` preservando frontmatter e wikilinks.
