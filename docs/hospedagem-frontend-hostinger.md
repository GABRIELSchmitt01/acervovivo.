# AcervoVivo Web — runbook de hospedagem (preparado, NAO executado)

Este documento prepara a publicação do Flutter Web em:

- **Frontend:** `acervovivo-app.duckdns.org` (hostname ainda nao existe — verificado em 2026-12-01)
- **API (intocada):** `https://acervovivo-api.duckdns.org`
- **Servidor:** VPS Ubuntu Hostinger (IP observado hoje no DNS da API: `189.24.21.202` — **confirme no painel Hostinger antes de usar**)
- **Destino:** `/var/www/acervovivo-app/current` -> `/var/www/acervovivo-app/releases/<timestamp>`

Nada abaixo foi executado. Nenhuma alteracao de DNS, Nginx, firewall, certificado ou deploy foi feita.

---

## 1. Estado constatado na inspecao

- Diretorio: `C:\Users\gabri\Documents\AcervoVivo` (repositorio correto).
- Branch: `main`; HEAD `ce622bda47d199ff3948e2aee8aaa84711d2f56b`.
- `origin/main` = HEAD (`0` commits de diferenca). Foram buscadas apenas referencias remotas; nenhum arquivo de trabalho foi tocado.
- Alteracoes locais preservadas (4 arquivos, nao commitados):
  - `app_flutter/lib/data/api_client.dart`
  - `app_flutter/lib/screens/librarian_screen.dart`
  - `app_flutter/lib/screens/profile_screen.dart`
  - `app_flutter/test/stability_test.dart`
- Existe um stash antigo (`refs/stash`); nao foi tocado.
- A URL do `origin` termina com `acervovivo..git` (dois pontos). Isso e intencional: veja `backend/DEPLOY_HOSTINGER.md`, linha 19. `git ls-remote origin HEAD` confirmou que funciona.
- Build presente: `app_flutter/build/web` com **38 arquivos / 42.015.414 bytes**.
  - `index.html` com `<base href="/">` (correto para a raiz do dominio).
  - `flutter_bootstrap.js`, `main.dart.js`, `manifest.json`, `favicon.png`, `icons/`, `assets/`, `canvaskit/`, `flutter_service_worker.js`, `version.json` presentes.
  - Build de `01/12/2026 03:29`, posterior a ultima alteracao de codigo (`03:20`).
  - O bundle contem as strings das novas validacoes locais, ou seja, ja inclui as alteracoes do working tree.
  - O bundle **nao contem** `acervovivo-api.duckdns.org` nem `127.0.0.1`.
- Flutter local: `3.47.7 stable`, Dart `3.13.5`.
- API: `/health` retornou HTTP 200 `{"status":"ok","service":"acervovivo-api"}`; `/docs` retornou HTTP 200 via HTTPS. Portas 80 e 443 da VPS respondem.
- DNS: `acervovivo-api.duckdns.org` -> `189.24.21.202`; `acervovivo-app.duckdns.org` -> **NXDOMAIN**.

---

## 2. DEMO_MODE e API

A build de demonstracao foi compilada com `DEMO_MODE=true`:

- `ApiClient.demoMode` e `bool.fromEnvironment('DEMO_MODE', defaultValue: false)`.
- Quando true, `baseUrl = ''` e **toda** operacao e atendida por dados em memoria; nao ha chamada HTTP.
- O default para builds normais continua `https://acervovivo-api.duckdns.org` — **nao foi alterado**.
- CORS da API hoje: `allow_origins` vem de `CORS_ORIGINS`, com default `*`. Como a build demo nao chama a API, nenhuma mudanca de CORS e necessaria agora.
- **Nao exponha credenciais reais no Flutter Web.** As contas de demonstracao estao embutidas no JavaScript e sao publicas; use somente dados ficticios. Nenhuma chave, token ou segredo de producao foi encontrado/colocado no bundle.

Se depois quiser uma build conectada a API (mudanca de producao, exige confirmacao):

```bash
flutter build web --release \
  --dart-define=DEMO_MODE=false \
  --dart-define=API_BASE_URL=https://acervovivo-api.duckdns.org
```

E, no backend, trocar `CORS_ORIGINS` para `https://acervovivo-app.duckdns.org` e reiniciar a API. **Nao faca isso durante a apresentacao demo.**

---

## 3. DuckDNS (fazer no navegador, sem colar token no chat)

1. Entrar em https://www.duckdns.org com a conta do projeto.
2. Criar/confirmar o dominio `acervovivo-app` (resultado: `acervovivo-app.duckdns.org`).
3. Apontar para o IP publico da VPS. Confirme o IP no painel Hostinger antes; o valor observado hoje no DNS da API e `189.24.21.202`.
4. **Nao alterar** o registro `acervovivo-api`.
5. Nao usar a opcao "current IP" sem conferir se o servidor de onde voce esta e a propria VPS.

Validar no Windows:

```powershell
Resolve-DnsName acervovivo-app.duckdns.org
nslookup acervovivo-app.duckdns.org
```

Esperado: registro A com o IP da VPS. Propagacao pode levar alguns minutos.

---

## 4. Preparar diretorios no servidor (somente apos confirmacao)

```bash
sudo mkdir -p /var/www/acervovivo-app/releases
sudo chown root:root /var/www/acervovivo-app
```

Nao existe mudanca de firewall: 80/443 ja estao abertas e a API continua em `127.0.0.1:8000` atras do proprio Nginx dela.

---

## 5. Enviar a build (somente apos confirmacao)

No PowerShell, na raiz do repositorio:

```powershell
$build = "app_flutter/build/web"
$release = Get-Date -Format "yyyyMMdd-HHmmss"
$sshTarget = "USUARIO@IP_DA_VPS"   # substituir pelo usuario SSH e IP confirmado

if (-not (Test-Path $build)) { throw "Build nao encontrada: $build" }
Get-ChildItem -Recurse -File $build | Measure-Object Length -Sum | Format-List Count,Sum

ssh $sshTarget "mkdir -p ~/acervovivo-upload/$release"
scp -r "$build/." "${sshTarget}:~/acervovivo-upload/$release/"
ssh $sshTarget "sudo mkdir -p /var/www/acervovivo-app/releases/$release && sudo cp -a ~/acervovivo-upload/$release/. /var/www/acervovivo-app/releases/$release/ && sudo chown -R root:root /var/www/acervovivo-app/releases/$release && sudo chmod -R a+rX /var/www/acervovivo-app/releases/$release"
ssh $sshTarget "sudo ln -sfn releases/$release /var/www/acervovivo-app/current.tmp && sudo mv -Tf /var/www/acervovivo-app/current.tmp /var/www/acervovivo-app/current && sudo nginx -t && sudo systemctl reload nginx"
```

Arquivos enviados: todo o conteudo de `app_flutter/build/web` (38 arquivos, ~42 MB), incluindo `index.html`, `flutter_bootstrap.js`, `main.dart.js`, `manifest.json`, `icons/`, `assets/`, `canvaskit/` e `flutter_service_worker.js`.

Interrupcao de servico: praticamente nenhuma. O upload vai para um release novo e a troca e um `mv` atomico do symlink `current`, seguido de `reload` do Nginx. A API e o banco nao sao reiniciados. Nenhum release antigo e apagado.

---

## 6. Nginx — etapa 1 (HTTP, para o Certbot)

Copiar `docs/nginx-acervovivo-app-http.conf` para `/etc/nginx/sites-available/acervovivo-app` no servidor. Antes de sobrescrever, verifique se o arquivo ja existe:

```bash
test -e /etc/nginx/sites-available/acervovivo-app && echo "EXISTE: inspecione antes" || echo "NAO existe"
```

Se nao existir:

```bash
sudo cp /caminho/para/nginx-acervovivo-app-http.conf /etc/nginx/sites-available/acervovivo-app
sudo ln -sfn /etc/nginx/sites-available/acervovivo-app /etc/nginx/sites-enabled/acervovivo-app
sudo nginx -t
sudo systemctl reload nginx
```

Pontos importantes do modelo:

- `server_name acervovivo-app.duckdns.org` exclusivo; **sem `default_server`**.
- `root /var/www/acervovivo-app/current`.
- `try_files $uri $uri/ /index.html` para rotas do Flutter.
- Extensoes conhecidas retornam `404` se faltarem, em vez de devolver HTML.
- `application/wasm` declarado explicitamente.
- `index.html` e `flutter_service_worker.js` sem cache longo.
- Nao mexe em `/etc/nginx/sites-available/acervovivo-api`.

---

## 7. Certificado HTTPS (somente depois do DNS validado)

```bash
sudo certbot --nginx -d acervovivo-app.duckdns.org
sudo certbot renew --dry-run
sudo systemctl status certbot.timer --no-pager
```

Depois do certificado, substitua pelo modelo final:

```bash
sudo cp /caminho/para/nginx-acervovivo-app.conf /etc/nginx/sites-available/acervovivo-app
sudo nginx -t
sudo systemctl reload nginx
```

O modelo final contem redirecionamento 80 -> 443, excecao para `/.well-known/acme-challenge/`, HSTS comentado (ative so apos o teste visual) e os mesmos caches/rotas da etapa 1.

**Nao declare HTTPS funcionando** ate os testes do item 9 passarem.

---

## 8. Testes HTTP que podem ser feitos por terminal

```bash
curl -I http://acervovivo-app.duckdns.org/          # esperado: 301 -> https
curl -I https://acervovivo-app.duckdns.org/         # esperado: 200 text/html
curl -I https://acervovivo-app.duckdns.org/main.dart.js
curl -I https://acervovivo-app.duckdns.org/flutter_bootstrap.js
curl -I https://acervovivo-app.duckdns.org/manifest.json
curl -I https://acervovivo-app.duckdns.org/assets/fonts/MaterialIcons-Regular.otf
curl -I https://acervovivo-app.duckdns.org/canvaskit/canvaskit.wasm   # Content-Type: application/wasm
curl -I https://acervovivo-app.duckdns.org/rota-inexistente           # 200 servindo index.html
curl -fsS https://acervovivo-api.duckdns.org/health                   # API intacta
```

---

## 9. Teste visual no navegador — preciso ser feito por voce

Nao tenho controle de navegador para afirmar que a interface renderizou. Abra em **janela anonima**, em outro dispositivo se possivel, sem VS Code e sem `flutter run`:

- [ ] `https://acervovivo-app.duckdns.org` abre com cadeado verde.
- [ ] Nao ha tela branca; o Flutter termina de carregar.
- [ ] Favicon, icones, fonte MaterialIcons e imagem de capa aparecem.
- [ ] Navegacao entre telas funciona.
- [ ] Catalogo abre e mostra os livros demo.
- [ ] Fluxo demonstrativo de emprestimo funciona (inclui devolucao, se fizer parte da demonstracao).
- [ ] Console sem erros criticos; aba Network sem 4xx/5xx importantes.
- [ ] HTTP redireciona para HTTPS.
- [ ] API continua acessivel em `https://acervovivo-api.duckdns.org/health`.

Se algo falhar, envie o erro exato do Console/Network (sem credenciais) que eu ajusto a configuracao.

---

## 10. Rollback sem apagar nada

Se uma release nova causar problema, aponte o symlink para a anterior:

```bash
sudo ln -sfn releases/<release-anterior> /var/www/acervovivo-app/current.tmp
sudo mv -Tf /var/www/acervovivo-app/current.tmp /var/www/acervovivo-app/current
sudo nginx -t && sudo systemctl reload nginx
```

Os releases antigos permanecem em `/var/www/acervovivo-app/releases/`.
