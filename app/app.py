import os

from flask import Flask, render_template, jsonify

app = Flask(__name__)

APP_NAME = os.getenv("APP_NAME", "InfraMonitor")
APP_VERSION = os.getenv("APP_VERSION", "1.0")


@app.route("/")
def home():
    return render_template("index.html")


@app.route("/health")
def health():
    return jsonify({
        "status": "healthy",
        "application": APP_NAME,
        "version": APP_VERSION
    })


if __name__ == "__main__":
    app.run(
        host=os.getenv("APP_HOST", "127.0.0.1"),
        port=int(os.getenv("APP_PORT", "5000")),
        debug=False,
    )
