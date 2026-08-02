from flask import Flask, render_template

app = Flask(__name__)


STUDENT = {
    "name": "นายภูวสิษฏ์ เอี่ยมสวยงาม",
    "name_en": "Mr. Phuwasit Eiamsouyngam",
    "student_id": "68130221",       
    "program": "วิศวกรรมคอมพิวเตอร์", 
    "faculty": "คณะวิศวกรรมศาสตร์",   
    "university": "มหาวิทยาลัยธุรกิจบัณฑิตย์",
    "course": "CT519 Cloud Computing",
    "email": "phuwasit@p-robotics.net",
    "github": "https://github.com/jcubuntu/dpu-ct519",  
    "domain": "https://ct519.makerrobotics.co.th",                   
}


@app.route("/")
def index():
    return render_template("index.html", s=STUDENT, page="home")


@app.route("/about")
def about():
    return render_template("about.html", s=STUDENT, page="about")


@app.route("/myresearch")
def myresearch():
    return render_template("myresearch.html", s=STUDENT, page="research")


@app.route("/healthz")
def healthz():
    return {"status": "ok"}, 200


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000, debug=True)
