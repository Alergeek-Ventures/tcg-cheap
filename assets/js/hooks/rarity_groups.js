// Tells the server which rarity groups of a set the visitor opened or closed,
// so it renders them the same when the list comes back (BrowseLive). A group
// that is as the server rendered it (`data-open`) has nothing to tell.
export default {
  mounted() {
    // `toggle` does not bubble; it also covers a group opened by a link to it.
    this.el.addEventListener("toggle", ({target}) => {
      if (target.open === target.hasAttribute("data-open")) return
      this.pushEvent("rarity-toggled", {rarity: target.dataset.rarity, open: target.open})
    }, true)
  }
}
