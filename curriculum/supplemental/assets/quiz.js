// Quiz widget for supplements. Markup:
//
//   <div class="quiz" data-answer="2">
//     <p class="q">Question?</p>
//     <button>first choice</button>
//     <button>second choice</button>
//     <p class="why" data-why="Shown once the right choice is picked."></p>
//   </div>
//
// data-answer is the 1-based index of the right button. A wrong pick is marked
// and can be retried; the explanation appears only after the right one, so the
// student has to retrieve the answer rather than read it.
document.querySelectorAll(".quiz").forEach((quiz) => {
  const answer = Number(quiz.dataset.answer);
  const why = quiz.querySelector(".why");
  quiz.querySelectorAll("button").forEach((button, i) => {
    button.type = "button";
    button.addEventListener("click", () => {
      if (i + 1 === answer) {
        button.classList.add("right");
        if (why) why.textContent = why.dataset.why;
      } else {
        button.classList.add("wrong");
        if (why) why.textContent = "Not that one. Try again.";
      }
    });
  });
});
