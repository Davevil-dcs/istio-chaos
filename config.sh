git clone https://github.com/Davevil-dcs/istio-chaos.git
cd istio-chaos
git switch experimento-podchaos
unlink .tools
./scripts/install-istio.sh
./scripts/deploy-bookinfo.sh
./scripts/install-chaos-mesh.sh
