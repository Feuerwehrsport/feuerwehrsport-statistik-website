import { Controller } from "@hotwired/stimulus"

// import preview: an unchecked line is not imported, so its person select is no longer required
export default class extends Controller {
  toggle(event) {
    const checked = event.target.checked
    const row = event.target.closest("tr")
    row.classList.toggle("valid-row", checked)
    row.classList.toggle("invalid-row", !checked)
    row.querySelectorAll("select.similar-people").forEach((select) => { select.required = checked })
  }
}
