.pragma library

function speedWanted(consuming, order, mode, nearby, link) {
  return consuming && !!link && order.includes("speed")
    && (mode === "always" || mode === "transfer" || (mode === "hover" && nearby))
}

function capsWanted(consuming, order) {
  return consuming && order.includes("caps")
}
