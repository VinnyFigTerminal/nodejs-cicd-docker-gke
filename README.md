# Node.js com Docker e GKE

A aplicação Express do [projeto base](https://gitlab.com/denilsonbonatti/gitlab-cicd-app-base) serve a página original em `/` e responde com JSON em `/healthz`. O Dockerfile, os testes e os dois pipelines usam Node.js 24.

| Branch | Etapas | Destino |
| --- | --- | --- |
| `main` | Teste | Validação da aplicação |
| `docker` | Teste → Build → Deploy | Docker Compose em um servidor |
| `kubernetes` | Teste → Build → Deploy | Google Kubernetes Engine (GKE) |

Cada pipeline de deploy está restrito à sua branch protegida e gera uma imagem com tag própria, composta pelo SHA curto do commit e ID do job. A referência com digest segue para o job de deploy por um artefato dotenv. O GitLab mostra os resultados do Jest no relatório JUnit.

## Testar localmente

```bash
cd app
npm ci
npm test
npm start
```

A página abre em [http://localhost:3000](http://localhost:3000). Para executar a imagem a partir da raiz:

```bash
docker build -t nodejs-cicd:local .
docker run --rm -p 127.0.0.1:3000:3000 nodejs-cicd:local
```

## Preparar o GitLab

1. Importe o repositório completo no GitLab, incluindo `main`, `docker` e `kubernetes`. Se a entrega exigir um fork nativo, faça [fork do projeto original](https://gitlab.com/denilsonbonatti/gitlab-cicd-app-base/-/forks/new) e envie as branches da cópia local para ele. O fork já traz a branch de exemplo `kubernetes`. Preserve-a com outro nome antes de substituí-la pela versão deste projeto, ou crie o fork com apenas a branch padrão, se essa opção estiver disponível.
2. Proteja as branches `docker` e `kubernetes` e habilite o Container Registry no projeto. Em **Settings → CI/CD**, habilite a opção de impedir deploys desatualizados.
3. Habilite um runner com executor Docker para o teste Jest sem tag. Registre um runner Linux de projeto e protegido com tag `docker-builder` para o build. Use executor Shell, Docker Engine com Buildx, `jq` e o plugin Buildx instalado no sistema. A conta do serviço do runner precisa acessar o Docker.
4. O login usa as variáveis predefinidas `CI_REGISTRY`, `CI_REGISTRY_IMAGE`, `CI_REGISTRY_USER` e `CI_REGISTRY_PASSWORD` do seu projeto. As credenciais do job autorizam a publicação e o pull no próprio GitLab Container Registry.

Consulte [regras de workflow](https://docs.gitlab.com/ci/yaml/workflow/) e [autenticação no Registry do GitLab](https://docs.gitlab.com/user/packages/container_registry/authenticate_with_container_registry/).

## Branch docker

Registre um runner de projeto com executor Shell e tag `docker-production` no servidor de destino. Configure-o como protegido, instale Docker Engine com Compose v2 compatível com `up --wait` e dê à conta do serviço do runner acesso ao Docker. Use hosts dedicados para os runners com acesso ao Docker e restrinja quem pode alterar as branches protegidas.

A variável opcional `APP_PORT` altera a porta publicada, com padrão `8080`. Permita essa porta no firewall da VM e nas regras de rede da nuvem. Execute o pipeline na branch `docker` e abra `http://IP-DO-SERVIDOR:8080`. O deploy aguarda o health check e tenta restaurar a imagem anterior em caso de falha na atualização.

## Branch kubernetes

Use um cluster GKE Standard zonal com três nós Linux x86-64. Crie os recursos no projeto Google Cloud autorizado. O cluster e o balanceador geram cobrança.

```bash
gcloud container clusters create nodejs-cicd \
  --project "$GCP_PROJECT_ID" --zone "$GKE_LOCATION" --num-nodes 3
gcloud container clusters get-credentials nodejs-cicd \
  --project "$GCP_PROJECT_ID" --location "$GKE_LOCATION"
kubectl create namespace nodejs-cicd
```

Registre um runner Shell de projeto protegido com tag `gke-production`, com Bash, Google Cloud CLI, `kubectl`, `gke-gcloud-auth-plugin` e acesso de rede à API do cluster.

Configure Workload Identity Federation para GitLab SaaS. No provedor com emissor `https://gitlab.com`, mapeie `google.subject=assertion.sub` e `attribute.project_id=assertion.project_id`. Restrinja a condição do provedor ao ID numérico do grupo, ID numérico do projeto e `assertion.ref_path=='refs/heads/kubernetes'`. Conceda `roles/iam.workloadIdentityUser` na conta de serviço ao principal federado daquele projeto e `roles/container.clusterViewer` no projeto Google Cloud à conta de serviço. No namespace, vincule uma Role com os verbos `get`, `list`, `watch`, `create` e `patch` para `apps/deployments` e `services` à identidade da conta de serviço Google (kind `User`, nome igual ao e-mail da conta).

| Variável GitLab | Valor |
| --- | --- |
| `GCP_PROJECT_ID` | ID do projeto Google Cloud |
| `GCP_WIF_PROVIDER` | `projects/NUMERO/locations/global/workloadIdentityPools/POOL/providers/PROVEDOR` |
| `GCP_SERVICE_ACCOUNT` | E-mail da conta de serviço usada no deploy |
| `GKE_CLUSTER` | Nome do cluster |
| `GKE_LOCATION` | Zona ou região do cluster |
| `K8S_NAMESPACE` | Opcional. Padrão `nodejs-cicd` |

Cadastre as variáveis como protegidas. Para o cluster baixar imagens privadas após o término do job, crie um deploy token do GitLab com escopo `read_registry` e grave-o como Secret no namespace escolhido. Defina `REGISTRY_READ_USER` e `REGISTRY_READ_TOKEN` no terminal do administrador antes do comando.

```bash
kubectl -n nodejs-cicd create secret docker-registry gitlab-registry \
  --docker-server=registry.gitlab.com \
  --docker-username="$REGISTRY_READ_USER" \
  --docker-password="$REGISTRY_READ_TOKEN"
```

Execute o pipeline na branch `kubernetes`. O deploy aplica um Deployment com três réplicas, sondas HTTP, e um Service `LoadBalancer` na porta 80. O job aguarda o rollout e a publicação do endereço externo. Consulte `kubectl -n nodejs-cicd get service nodejs-app` para acessar a página.

[Workload Identity Federation para pipelines](https://docs.cloud.google.com/iam/docs/workload-identity-federation-with-deployment-pipelines) · [Autenticação do kubectl no GKE](https://docs.cloud.google.com/kubernetes-engine/docs/how-to/cluster-access-for-kubectl)
