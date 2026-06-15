from ddtrace import patch_all

patch_all()

from flask import Flask, jsonify


app = Flask(__name__)


@app.get("/")
def index():
    return jsonify(message="hello from flask on minikube")


@app.get("/healthz")
def healthz():
    return jsonify(status="ok")


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
