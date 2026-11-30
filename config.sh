git clone https://github.com/Davevil-dcs/istio-chaos.git
cd istio-chaos
git switch experimento-podchaos
unlink .tools
./scripts/install-istio.sh
./scripts/deploy-bookinfo.sh
./scripts/install-chaos-mesh.sh

//Revisar puertos//
kubectl get svc -n istio-system

/////Experimento 1/////

//Revisar estado de los pods
kubectl get pods -n bookinfo --show-labels

//Ejecutar experimento
kubectl apply -f experiments/01-podchaos-reviews/podchaos-reviews.yaml

//Revisar si sigue respondiendo 
curl -I http://localhost:32666/productpage

/////Experimento 2/////

//Ejecutar experimento
kubectl apply -f experiments/02-pod-failure/pod-failure.yaml

//Revisar de forma continua el estado de los pods
kubectl get pods -n bookinfo -w

//Eliminar experimento
kubectl delete podchaos ratings-pod-failure -n bookinfo

//En caso de incendios eliminar pod
kubectl delete pod ratings-v1-596d78db9c-pt6hx -n bookinfo

/////Experimento 3/////

//Revisar latencia
kubectl exec -n bookinfo deploy/productpage-v1 -c productpage -- python -u -c "import urllib.request,time
u='http://reviews:9080/reviews/0'
for i in range(40):
 t=time.time()
 try:
  r=urllib.request.urlopen(u,timeout=8)
  print('Peticion:',i+1,'HTTP:',r.status,'Tiempo:',round(time.time()-t,3),'s',flush=True)
 except Exception as e:
  print('Peticion:',i+1,'ERROR:',e,flush=True)
 time.sleep(1)"

//Abrir otra terminal

//Ejecutar experimento
kubectl apply -f experiments/03-network-delay/network-delay.yaml

/////Experimento 4/////

//Revisar tiempo de solicitudes 
kubectl exec -n bookinfo deploy/reviews-v1 -c reviews -- sh -c '
i=1
while true; do
  echo -n "$(date +%T) Prueba $i: "
  curl -s -o /dev/null \
    -w "HTTP: %{http_code} | Tiempo: %{time_total}s\n" \
    --max-time 5 http://ratings:9080/ratings/0
  i=$((i+1))
  sleep 1
done'

//Abrir otra terminal

//Ejecutar experimento
kubectl apply -f experiments/04-network-loss/network-loss.yaml

 
/////Experimento 5/////


//Ejecutar experimento
kubectl apply -f experiments/05-istio-fault-injection/fault-injection.yaml

//Obtenemos la ip del nodo
kubectl get nodes -o wide

//Hacemos solicitud a review y a productpage
curl -i http://192.168:31670/reviews/0
curl -i http://IP_DEL_NODO:31670/productpage

//Ejecutar experimento 2da parte
kubectl apply -f http-delay.yaml

//Comprobar delay
for i in $(seq 1 5); do
  echo -n "Prueba $i: "
  curl -sS -o /dev/null \
    -w "HTTP: %{http_code} | Tiempo: %{time_total}s\n" \
    http://172.30.1.2:31670/reviews/0
done

/////Istio mTLS/////

//Ejecutar
kubectl apply -f ~/istio-chaos/experiments/06-istio-mtls/peer-authentication.yaml

//Revisar Pod y autenticacion
/root/istio-chaos/.tools/istio-1.32.0/bin/istioctl x describe pod \
-n bookinfo \
$(kubectl get pods -n bookinfo -l app=productpage \
-o jsonpath='{.items[0].metadata.name}')

//Revisar comunicacion entre microservicios (productpage - reviews)
kubectl exec -n bookinfo deploy/productpage-v1 -c productpage -- \
python -c "import urllib.request; u='http://reviews:9080/reviews/0'; r=urllib.request.urlopen(u); print('HTTP:',r.status); print(r.read().decode()[:300])"

//Crear pod temporal
kubectl run mtls-test -n bookinfo \
  --image=python:3.12-slim \
  --restart=Never \
  --annotations="sidecar.istio.io/inject=false" \
  --command -- sleep 3600

//Comprobar rechazo de trafico sin mTLS
kubectl exec -n bookinfo mtls-test -- \
python -c "import urllib.request; u='http://reviews:9080/reviews/0'; exec('try:\n r=urllib.request.urlopen(u,timeout=5)\n print(\"HTTP:\",r.status)\nexcept Exception as e:\n print(type(e).__name__,e)')"

