IMAGE := hello-flask:dev

.PHONY: build deploy url error

build:
	minikube image build -t $(IMAGE) .

deploy: build
	kubectl apply -f app.yaml
	kubectl rollout restart deployment hello-app
	kubectl rollout status deployment hello-app

url:
	@minikube service hello-app --url

error:
	curl -i $$(minikube service hello-app --url)/error
