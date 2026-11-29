from flask import Flask, render_template

app = Flask(__name__)
APP_VERSION = "0.0.1"


@app.get("/")
def home():
    return render_template("index.html", version=APP_VERSION)
