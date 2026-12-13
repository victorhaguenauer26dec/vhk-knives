const categoryLabels = {
  knives: "COUTEAU FAIT MAIN",
  leather: "TRAVAIL DU CUIR",
  workshop: "VIE D’ATELIER"
};

const imageAssets = window.GALLERY_ASSETS || { knives: [], leather: [], workshop: [] };
const gallery = document.querySelector("#gallery");
const emptyState = document.querySelector("#gallery-empty");
const dialog = document.querySelector(".detail-dialog");
let activeCategory = "knives";
let activeItem = null;
let activeImageIndex = 0;

function getDetails(category, id) {
  const item = (imageAssets[category] || []).find((entry) => entry.id === id);
  if (category === "knives") return item?.details || { title: `Couteau ${String(id).padStart(2, "0")}` };
  if (category === "leather") return { title: item?.caption || `Pièce de cuir ${String(id).padStart(2, "0")}`, caption: item?.caption || "" };
  return { title: item?.caption || `Photo d’atelier ${String(id).padStart(2, "0")}`, caption: item?.caption || "" };
}

function getSubtitle(category, details) {
  if (category === "knives") return [details.steel, details.technique].filter(Boolean).join(" · ") || "Pièce façonnée à la main";
  return details.caption || "";
}

function renderGallery(category) {
  activeCategory = category;
  const items = imageAssets[category] || [];
  gallery.replaceChildren();
  gallery.dataset.category = category;
  gallery.setAttribute("aria-labelledby", `tab-${category}`);
  emptyState.hidden = items.length > 0;
  document.querySelector("#gallery-total").textContent = `${String(items.length).padStart(2, "0")} ${category === "knives" ? "PIÈCES" : "SÉRIES"}`;

  items.forEach((item, index) => {
    const details = getDetails(category, item.id);
    const card = document.createElement("article");
    card.className = "work-card";
    card.tabIndex = 0;
    card.setAttribute("role", "button");
    card.setAttribute("aria-label", `Découvrir ${details.title}`);

    const media = document.createElement("div");
    media.className = "card-image-wrap";
    const image = document.createElement("img");
    image.className = "card-image";
    image.src = item.images[0];
    image.alt = details.title;
    image.loading = index < 3 ? "eager" : "lazy";
    image.decoding = "async";
    media.append(image);

    const number = document.createElement("span");
    number.className = "card-index";
    number.textContent = String(item.id).padStart(2, "0");
    media.append(number);

    if (item.images.length > 1) {
      const count = document.createElement("span");
      count.className = "card-image-count";
      count.textContent = `${item.images.length} PHOTOS`;
      media.append(count);
    }

    const copy = document.createElement("div");
    copy.className = "card-copy";
    const overline = document.createElement("p");
    overline.className = "card-overline";
    overline.textContent = category === "knives" && details.type ? details.type : categoryLabels[category];
    const title = document.createElement("h3");
    title.className = "card-title";
    title.textContent = details.title;
    copy.append(overline, title);

    const subtitleText = getSubtitle(category, details);
    if (subtitleText) {
      const subtitle = document.createElement("p");
      subtitle.className = "card-subtitle";
      subtitle.textContent = subtitleText;
      copy.append(subtitle);
    }

    card.append(media, copy);
    card.addEventListener("click", () => openItem(category, item));
    card.addEventListener("keydown", (event) => {
      if (event.key === "Enter" || event.key === " ") {
        event.preventDefault();
        openItem(category, item);
      }
    });
    gallery.append(card);
  });

  document.querySelectorAll(".category-tab").forEach((tab) => {
    const selected = tab.dataset.category === category;
    tab.classList.toggle("is-active", selected);
    tab.setAttribute("aria-selected", String(selected));
    tab.tabIndex = selected ? 0 : -1;
  });
}

function openItem(category, item) {
  activeItem = { category, item, details: getDetails(category, item.id) };
  activeImageIndex = 0;
  const specs = [];
  if (category === "knives") {
    const fields = [["Acier", "steel"], ["Manche", "handle"], ["Technique", "technique"], ["Dimensions", "dimensions"], ["Prix", "price"]];
    fields.forEach(([label, key]) => {
      if (activeItem.details[key]) specs.push([label, activeItem.details[key]]);
    });
  }
  document.querySelector(".dialog-kicker").textContent =
    category === "knives" ? (activeItem.details.type || categoryLabels[category]) : categoryLabels[category];
  document.querySelector(".dialog-title").textContent = activeItem.details.title;
  document.querySelector(".dialog-description").textContent = getSubtitle(category, activeItem.details);
  const specList = document.querySelector(".dialog-specs");
  specList.replaceChildren();
  specs.forEach(([label, value]) => {
    const row = document.createElement("div");
    row.className = "spec-row";
    const term = document.createElement("dt");
    term.textContent = label;
    const description = document.createElement("dd");
    description.textContent = value;
    row.append(term, description);
    specList.append(row);
  });
  updateDialogImage();
  dialog.showModal();
}

function updateDialogImage() {
  if (!activeItem) return;
  const { item, details } = activeItem;
  const image = item.images[activeImageIndex];
  const mainImage = document.querySelector(".dialog-image");
  mainImage.src = image;
  mainImage.alt = details.title;
  document.querySelector(".dialog-counter").textContent = `${String(activeImageIndex + 1).padStart(2, "0")} / ${String(item.images.length).padStart(2, "0")}`;
  document.querySelector(".dialog-prev").hidden = item.images.length < 2;
  document.querySelector(".dialog-next").hidden = item.images.length < 2;

  const thumbnails = document.querySelector(".dialog-thumbnails");
  thumbnails.replaceChildren();
  if (item.images.length > 1) {
    item.images.forEach((src, index) => {
      const button = document.createElement("button");
      button.className = `dialog-thumb${index === activeImageIndex ? " is-active" : ""}`;
      button.type = "button";
      button.setAttribute("aria-label", `Afficher l’image ${index + 1}`);
      button.setAttribute("aria-current", String(index === activeImageIndex));
      const thumb = document.createElement("img");
      thumb.src = src;
      thumb.alt = "";
      thumb.loading = "lazy";
      button.append(thumb);
      button.addEventListener("click", () => {
        activeImageIndex = index;
        updateDialogImage();
      });
      thumbnails.append(button);
    });
  }
}

document.querySelectorAll(".category-tab").forEach((tab) => {
  tab.addEventListener("click", () => renderGallery(tab.dataset.category));
});

document.querySelectorAll("[data-nav-category]").forEach((link) => {
  link.addEventListener("click", () => renderGallery(link.dataset.navCategory));
});

document.querySelector(".dialog-close").addEventListener("click", () => dialog.close());
document.querySelector(".dialog-prev").addEventListener("click", () => {
  if (!activeItem) return;
  activeImageIndex = (activeImageIndex - 1 + activeItem.item.images.length) % activeItem.item.images.length;
  updateDialogImage();
});
document.querySelector(".dialog-next").addEventListener("click", () => {
  if (!activeItem) return;
  activeImageIndex = (activeImageIndex + 1) % activeItem.item.images.length;
  updateDialogImage();
});
dialog.addEventListener("click", (event) => {
  if (event.target === dialog) dialog.close();
});
dialog.addEventListener("keydown", (event) => {
  if (!activeItem || activeItem.item.images.length < 2) return;
  if (event.key === "ArrowRight") document.querySelector(".dialog-next").click();
  if (event.key === "ArrowLeft") document.querySelector(".dialog-prev").click();
});

const menuToggle = document.querySelector(".menu-toggle");
const mainNav = document.querySelector(".main-nav");
menuToggle.addEventListener("click", () => {
  const expanded = menuToggle.getAttribute("aria-expanded") === "true";
  menuToggle.setAttribute("aria-expanded", String(!expanded));
  mainNav.classList.toggle("is-open", !expanded);
});
mainNav.addEventListener("click", (event) => {
  if (event.target.closest("a")) {
    mainNav.classList.remove("is-open");
    menuToggle.setAttribute("aria-expanded", "false");
  }
});

document.querySelectorAll("[data-count]").forEach((count) => {
  count.textContent = (imageAssets[count.dataset.count] || []).length;
});
document.querySelector("#year").textContent = new Date().getFullYear();
renderGallery("knives");
