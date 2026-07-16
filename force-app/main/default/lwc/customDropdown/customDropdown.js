import { LightningElement, api, track } from 'lwc';

export default class CustomDropdown extends LightningElement {
    @api options = []; // Array of { label: '...', value: '...' } OR simple strings
    @api placeholder = 'Select...';
    @api name = '';
    @api disabled = false;
    @api hasError = false;
    @api allowSearch = false;

    _value = '';

    @api
    get value() {
        return this._value;
    }
    set value(val) {
        this._value = val || '';
    }

    @track isOpen = false;
    @track searchQuery = '';

    // We add a global click listener when the dropdown is open to close it when clicking outside
    connectedCallback() {
        this._outsideClickListener = this.handleOutsideClick.bind(this);
        document.addEventListener('click', this._outsideClickListener);
    }

    disconnectedCallback() {
        document.removeEventListener('click', this._outsideClickListener);
    }

    handleOutsideClick(event) {
        if (!this.isOpen) return;
        // Check if the click happened inside our component using composedPath()
        const path = event.composedPath();
        const isClickInside = path.some(
            (element) => element === this.template.querySelector('[data-id="dropdown-container"]')
        );
        if (!isClickInside) {
            this.isOpen = false;
            this.searchQuery = '';
        }
    }

    toggleDropdown(event) {
        event.stopPropagation();
        if (this.disabled) return;
        this.isOpen = !this.isOpen;
        if (!this.isOpen) {
            this.searchQuery = '';
        }
    }

    stopPropagation(event) {
        event.stopPropagation();
    }

    handleKeyDown(event) {
        if (this.disabled) return;
        if (event.key === 'Enter' || event.key === ' ' || event.key === 'Spacebar') {
            event.preventDefault();
            this.isOpen = !this.isOpen;
        } else if (event.key === 'Escape' && this.isOpen) {
            event.preventDefault();
            this.isOpen = false;
            const trigger = this.template.querySelector('[data-id="dropdown-trigger"]');
            if (trigger) trigger.focus();
        }
    }

    selectOption(event) {
        event.stopPropagation();
        const selectedValue = event.currentTarget.dataset.value;
        this._value = selectedValue;
        this.isOpen = false;
        this.searchQuery = '';

        // Fire custom change event matching standard LWC/DOM structures
        this.dispatchEvent(new CustomEvent('change', {
            detail: {
                value: selectedValue,
                name: this.name
            }
        }));
    }

    handleSearchInput(event) {
        event.stopPropagation();
        this.searchQuery = event.target.value;
    }

    get formattedOptions() {
        if (!this.options) return [];
        return this.options.map(opt => {
            const label = typeof opt === 'object' ? opt.label : opt;
            const val = typeof opt === 'object' ? opt.value : opt;
            const isSelected = String(val) === String(this.value);
            return {
                label: label,
                value: val,
                class: isSelected ? 'dropdown-option selected-option' : 'dropdown-option'
            };
        });
    }

    get filteredOptions() {
        const options = this.formattedOptions;
        if (!this.allowSearch || !this.searchQuery) {
            return options;
        }
        const query = this.searchQuery.toLowerCase();
        return options.filter(opt => String(opt.label).toLowerCase().includes(query));
    }

    get selectedLabel() {
        if (this.value === undefined || this.value === null || this.value === '') {
            return this.placeholder;
        }
        if (!this.options || this.options.length === 0) {
            return this.value || this.placeholder;
        }
        const found = this.options.find(opt => {
            const val = typeof opt === 'object' ? opt.value : opt;
            return String(val) === String(this.value);
        });
        if (found) {
            return typeof found === 'object' ? found.label : found;
        }
        // If not found but value exists (like simple strings in array)
        const simpleFound = this.options.includes(this.value);
        if (simpleFound) return this.value;
        
        return this.value || this.placeholder;
    }

    get triggerClass() {
        let cls = 'dropdown-trigger';
        if (this.disabled) cls += ' disabled';
        if (this.hasError) cls += ' error';
        if (this.isOpen) cls += ' open';
        return cls;
    }

    get selectedLabelClass() {
        const isPlaceholder = this.value === undefined || this.value === null || this.value === '';
        return isPlaceholder ? 'selected-value placeholder' : 'selected-value';
    }
}