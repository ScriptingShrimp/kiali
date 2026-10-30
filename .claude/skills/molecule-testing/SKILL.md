---
name: molecule-testing
description: Run Kiali operator molecule tests against minikube, KinD, or OpenShift clusters, including cluster prerequisites, dev-image builds, and the run-molecule-tests.sh flags (-udi, -hcrp, -at). Use when the user mentions molecule tests, testing operator playbooks or roles, or asks how to run/validate kiali-operator changes end-to-end.
---
### Molecule Tests

Molecule tests validate operator functionality end-to-end.

#### Running Molecule Tests

Molecule tests work on minikube, KinD, and OpenShift. The workflow is similar for all three.

**Step 1: Ensure cluster is ready**

For **Minikube**:
```bash
export CLUSTER_TYPE=minikube
export MINIKUBE_PROFILE=ci
export DORP=podman
export CLIENT_EXE=kubectl

# Start cluster with Hydra (required for some molecule tests)
./hack/k8s-minikube.sh --hydra-enabled true -mp ci start

# Install Istio
./hack/istio/install-istio-via-istioctl.sh --client-exe ${CLIENT_EXE}
```

For **KinD**:
```bash
export CLUSTER_TYPE=kind
export KIND_NAME=ci
export DORP=docker  # podman will likely not work, using only docker
export CLIENT_EXE=kubectl

# Start cluster with Hydra (required for some molecule tests)
./hack/start-kind.sh --name ${KIND_NAME} --enable-hydra true

# Install Istio
./hack/istio/install-istio-via-istioctl.sh --client-exe ${CLIENT_EXE}
```

For **OpenShift**:
```bash
export CLUSTER_TYPE=openshift
export DORP=podman
export CLIENT_EXE=oc

# Start cluster
./hack/crc-openshift.sh start

# Install Istio
./hack/istio/install-istio-via-istioctl.sh -c ${CLIENT_EXE}
```

**Step 2: Verify Kiali is not already deployed**
```bash
${CLIENT_EXE} get deployments -A -l app.kubernetes.io/name=kiali
${CLIENT_EXE} get deployments -A -l app.kubernetes.io/name=kiali-operator

# If Kiali is deployed, purge it
./hack/purge-kiali-from-cluster.sh -c ${CLIENT_EXE}

# Wait for CRDs to be removed
timeout 60 bash -c "until ! ${CLIENT_EXE} get crd | grep kiali; do sleep 2; done"
```

**Step 3: Build and push dev images**
```bash
# For Minikube:
make CLUSTER_TYPE=minikube MINIKUBE_PROFILE=ci build-ui build test cluster-push

# For KinD:
make CLUSTER_TYPE=kind KIND_NAME=ci  build-ui build test cluster-push

# For OpenShift:
make CLUSTER_TYPE=openshift build-ui build test cluster-push
```

**Step 4: Run molecule tests**

The `-udi` (`--use-dev-images`) flag controls whether to use dev images:
- Set to `true` to test your local code changes (requires Step 3: build and push dev images first)
- Set to `false` to test with latest images published on quay.io

The `-hcrp` (`--helm-charts-repo-pull`) flag controls whether to pull the helm-charts repository:
- Set to `true` to pull the latest helm-charts from the remote repository
- Set to `false` if your local helm-charts repo has a branch with no remote (avoids git pull errors)

```bash
# For Minikube:
./hack/run-molecule-tests.sh \
  --client-exe "$(which kubectl)" \
  --cluster-type minikube \
  --minikube-profile ci \
  -udi true \
  -hcrp false \
  -at "token-test"

# For KinD:
./hack/run-molecule-tests.sh \
  --client-exe "$(which kubectl)" \
  --cluster-type kind \
  -udi true \
  -hcrp false \
  -at "token-test"

# For OpenShift:
./hack/run-molecule-tests.sh \
  --client-exe "$(which oc)" \
  --cluster-type openshift \
  -udi true \
  -hcrp false \
  -at "token-test"
```

#### Molecule Test Locations

Tests are in `kiali-operator/molecule/`. Each subdirectory is a test scenario (e.g., `config-values-test`, `token-test`).

---

## File Protection Rules

