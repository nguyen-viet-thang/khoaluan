// Map picker for delivery addresses (Views/Shared/_MapPicker). Leaflet + OpenStreetMap tiles; address search and
// reverse lookup use OpenStreetMap Nominatim (max ~1 request/second, so lookups are debounced).
(function () {
    'use strict';
    if (window.ppMapPickerReady) return;
    window.ppMapPickerReady = true;

    const NOMINATIM = 'https://nominatim.openstreetmap.org';
    const DEFAULT_CENTER = [10.7769, 106.7009]; // Ho Chi Minh City
    const fmt = (value) => Number(value).toFixed(6);

    function init(root) {
        if (root.dataset.ready || typeof L === 'undefined') return;
        root.dataset.ready = '1';

        const latInput = document.querySelector(root.dataset.latInput);
        const lngInput = document.querySelector(root.dataset.lngInput);
        const addressInput = document.querySelector(root.dataset.addressInput);
        const status = root.querySelector('[data-map-status]');
        const clearButton = root.querySelector('[data-map-clear]');
        const suggest = root.querySelector('[data-map-suggest]');
        const suggestText = root.querySelector('[data-map-suggest-text]');
        const results = root.querySelector('[data-map-results]');
        const search = root.querySelector('[data-map-search]');

        const startLat = parseFloat(latInput?.value);
        const startLng = parseFloat(lngInput?.value);
        const hasStart = !Number.isNaN(startLat) && !Number.isNaN(startLng);

        const map = L.map(root.querySelector('[data-map-canvas]'), { scrollWheelZoom: false })
            .setView(hasStart ? [startLat, startLng] : DEFAULT_CENTER, hasStart ? 17 : 12);
        L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
            maxZoom: 19,
            attribution: '&copy; <a href="https://www.openstreetmap.org/copyright" target="_blank" rel="noopener">OpenStreetMap</a>'
        }).addTo(map);
        map.on('focus', () => map.scrollWheelZoom.enable());
        map.on('blur', () => map.scrollWheelZoom.disable());

        const icon = L.divIcon({ className: 'map-picker__pin', html: '<i class="fa fa-map-marker"></i>', iconSize: [36, 44], iconAnchor: [18, 42] });
        let marker = null;
        let lookupTimer = 0;

        function setStatus(html) { status.innerHTML = html; }

        function place(lat, lng, { lookup = true, zoom = false } = {}) {
            if (!marker) {
                marker = L.marker([lat, lng], { draggable: true, icon }).addTo(map);
                marker.on('dragend', () => {
                    const point = marker.getLatLng();
                    place(point.lat, point.lng);
                });
            } else {
                marker.setLatLng([lat, lng]);
            }

            if (zoom) map.setView([lat, lng], Math.max(map.getZoom(), 17));
            if (latInput) latInput.value = fmt(lat);
            if (lngInput) lngInput.value = fmt(lng);
            clearButton.hidden = false;
            setStatus(`<i class="fa fa-check-circle"></i> Đã ghim vị trí (${fmt(lat)}, ${fmt(lng)}). Kéo ghim để chỉnh chính xác hơn.`);
            if (lookup) reverseLookup(lat, lng);
        }

        function clear() {
            if (marker) { map.removeLayer(marker); marker = null; }
            if (latInput) latInput.value = '';
            if (lngInput) lngInput.value = '';
            clearButton.hidden = true;
            suggest.hidden = true;
            setStatus('<i class="fa fa-hand-pointer-o"></i> Bấm vào bản đồ để ghim vị trí giao hàng (không bắt buộc).');
        }

        function reverseLookup(lat, lng) {
            clearTimeout(lookupTimer);
            lookupTimer = setTimeout(async () => {
                try {
                    const response = await fetch(`${NOMINATIM}/reverse?format=jsonv2&accept-language=vi&lat=${lat}&lon=${lng}`);
                    if (!response.ok) return;
                    const data = await response.json();
                    if (data && data.display_name) {
                        suggestText.textContent = data.display_name;
                        suggest.hidden = false;
                    }
                } catch { /* offline: the customer types the address themselves */ }
            }, 900);
        }

        async function runSearch() {
            const query = search.value.trim();
            results.innerHTML = '';
            results.hidden = true;
            if (query.length < 3) return;
            try {
                const response = await fetch(`${NOMINATIM}/search?format=jsonv2&accept-language=vi&countrycodes=vn&limit=5&q=${encodeURIComponent(query)}`);
                const items = response.ok ? await response.json() : [];
                if (!items.length) {
                    results.innerHTML = '<li class="is-empty">Không tìm thấy, hãy thử ghi rõ quận/huyện hoặc bấm trực tiếp lên bản đồ.</li>';
                    results.hidden = false;
                    return;
                }

                for (const item of items) {
                    const li = document.createElement('li');
                    const button = document.createElement('button');
                    button.type = 'button';
                    button.textContent = item.display_name; // textContent: never inject remote text as HTML
                    button.addEventListener('click', () => {
                        results.hidden = true;
                        place(parseFloat(item.lat), parseFloat(item.lon), { lookup: false, zoom: true });
                        suggestText.textContent = item.display_name;
                        suggest.hidden = false;
                    });
                    li.append(button);
                    results.append(li);
                }
                results.hidden = false;
            } catch {
                results.innerHTML = '<li class="is-empty">Không kết nối được dịch vụ bản đồ.</li>';
                results.hidden = false;
            }
        }

        map.on('click', (event) => place(event.latlng.lat, event.latlng.lng));
        clearButton.addEventListener('click', clear);
        root.querySelector('[data-map-use-address]').addEventListener('click', () => {
            if (addressInput) {
                addressInput.value = suggestText.textContent;
                addressInput.dispatchEvent(new Event('input', { bubbles: true }));
                addressInput.focus();
            }
            suggest.hidden = true;
        });
        search.addEventListener('keydown', (event) => {
            if (event.key === 'Enter') {
                event.preventDefault(); // do not submit the surrounding form
                runSearch();
            }
        });
        search.addEventListener('search', runSearch);
        root.querySelector('[data-map-locate]').addEventListener('click', () => {
            if (!navigator.geolocation) {
                setStatus('<i class="fa fa-exclamation-circle"></i> Trình duyệt không hỗ trợ định vị.');
                return;
            }
            setStatus('<i class="fa fa-spinner fa-spin"></i> Đang lấy vị trí của bạn…');
            navigator.geolocation.getCurrentPosition(
                (position) => place(position.coords.latitude, position.coords.longitude, { zoom: true }),
                () => setStatus('<i class="fa fa-exclamation-circle"></i> Không lấy được vị trí (bạn có thể đã từ chối quyền định vị).'),
                { enableHighAccuracy: true, timeout: 10000 });
        });

        // Another script (e.g. picking a saved address at checkout) can move the pin.
        root.addEventListener('map-picker:set', (event) => {
            const { lat, lng } = event.detail || {};
            if (typeof lat === 'number' && typeof lng === 'number') {
                place(lat, lng, { lookup: false, zoom: true });
                suggest.hidden = true;
            } else {
                clear();
            }
        });

        if (hasStart) place(startLat, startLng, { lookup: false });
        root.mapPicker = map;
    }

    function start() {
        document.querySelectorAll('.map-picker').forEach((root) => {
            // Leaflet needs a visible container: initialise (or resize) when the picker becomes visible.
            const observer = new IntersectionObserver((entries) => {
                if (entries.some((entry) => entry.isIntersecting)) {
                    init(root);
                    root.mapPicker?.invalidateSize();
                }
            });
            observer.observe(root);
        });
    }

    if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', start);
    } else {
        start();
    }
})();
