const surveyForm = document.querySelector("#survey-form");
const detailLabel = surveyForm.querySelector('label[for="detail"]');

surveyForm.addEventListener("change", (event) => {
    const input = event.target;
    if (input.name === "activity" && input.checked) {
        detailLabel.firstChild.textContent = input.dataset.question + " ";
    }
});
