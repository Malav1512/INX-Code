import { LightningElement, track } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import getAllDevices from '@salesforce/apex/PartnerPortalDeviceController.getAllDevices';

export default class DeviceTable extends NavigationMixin(LightningElement) {
    @track devices = [];
    @track isLoading = true;
    @track searchKey = '';
    @track currentPage = 1;
    @track pageSize = '15';
    @track showDropdown = false;
    _documentClickListenerAdded = false;
    _documentClickHandler = event => {
        const container = this.template.querySelector('.dropdown-container');
        if (!container) return;

        const path = event.composedPath ? event.composedPath() : null;
        const clickedInside = path
            ? path.includes(container)
            : (event.target && event.target.closest && event.target.closest('.dropdown-container'));

        if (!clickedInside) {
            this.showDropdown = false;
            this._removeDocumentClickListener();
        }
    };

    selectedFilter = 'All';
    pageSizeOptions = [
        { label: '10', value: '10' },
        { label: '15', value: '15' },
        { label: '20', value: '20' },
        { label: '25', value: '25' },
        { label: '50', value: '50' }
    ];
    filterOptions = [
        { label: 'Total Devices', value: 'All' },
        { label: 'Active', value: 'Active' },
        { label: 'Unassigned', value: 'Unassigned' }
    ];

    connectedCallback() {
        this.loadDevices();
    }

    loadDevices() {
        this.isLoading = true;
        return getAllDevices({ statusFilter: this.selectedFilter })
            .then(data => {
                this.devices = data;
                this.currentPage = 1;
                this.isLoading = false;
                return data;
            })
            .catch(error => {
                console.error('Error fetching devices:', error);
                this.devices = [];
                this.currentPage = 1;
                this.isLoading = false;
                return Promise.reject(error);
            });
    }

    handleFilterChange(event) {
        this.selectedFilter = event.detail.value;
        this.currentPage = 1;
        this.loadDevices();
    }

    handleSearch(event) {
        this.searchKey = event.target.value.toLowerCase();
        this.currentPage = 1;
    }

    handlePageSizeChange(event) {
        const newSize = parseInt(event.currentTarget.dataset.value, 10);
        if (!isNaN(newSize) && newSize > 0) {
            this.pageSize = String(newSize);
            this.currentPage = 1;
        }
        this.showDropdown = false;
        this._removeDocumentClickListener();
    }

    toggleDropdown() {
        this.showDropdown = !this.showDropdown;
        if (this.showDropdown) {
            // Delay adding listener so the opening click doesn't immediately close it
            setTimeout(() => this._addDocumentClickListener(), 0);
        } else {
            this._removeDocumentClickListener();
        }
    }

    handleDropdownClick(event) {
        // Prevent clicks inside the dropdown from bubbling to document
        event.stopPropagation();
    }

    _addDocumentClickListener() {
        if (!this._documentClickListenerAdded) {
            document.addEventListener('click', this._documentClickHandler);
            this._documentClickListenerAdded = true;
        }
    }

    _removeDocumentClickListener() {
        if (this._documentClickListenerAdded) {
            document.removeEventListener('click', this._documentClickHandler);
            this._documentClickListenerAdded = false;
        }
    }

    disconnectedCallback() {
        this._removeDocumentClickListener();
    }

    get pageSizeValue() {
        return String(this.pageSize);
    }

    get filteredDevices() {
        let devices = [...this.devices];

        if (this.searchKey) {
            devices = devices.filter(device =>
                (device.serial && device.serial.toLowerCase().includes(this.searchKey)) ||
                (device.type && device.type.toLowerCase().includes(this.searchKey)) ||
                (device.assignedTo && device.assignedTo.toLowerCase().includes(this.searchKey))
            );
        }

        return devices.map(device => this.mapDevice(device));
    }

    get hasDevices() {
        return this.filteredDevices && this.filteredDevices.length > 0;
    }

    get totalDevicesCount() {
        return this.filteredDevices.length;
    }

    get paginatedDevices() {
        const start = (this.currentPage - 1) * this.pageSize;
        const end = this.currentPage * this.pageSize;
        return this.filteredDevices.slice(start, end);
    }

    get totalPages() {
        return Math.ceil(this.filteredDevices.length / this.pageSize) || 1;
    }

    get showingStart() {
        if (this.filteredDevices.length === 0) return 0;
        return (this.currentPage - 1) * this.pageSize + 1;
    }

    get showingEnd() {
        return Math.min(this.currentPage * this.pageSize, this.filteredDevices.length);
    }

    get isFirstPage() {
        return this.currentPage <= 1;
    }

    get isLastPage() {
        return this.currentPage >= this.totalPages;
    }

    get pageNumbers() {
        const pages = [];
        for (let i = 1; i <= this.totalPages; i++) {
            pages.push({
                number: i,
                className: i === this.currentPage ? 'page-btn active' : 'page-btn'
            });
        }
        return pages;
    }

    handlePrevious() {
        if (this.currentPage > 1) {
            this.currentPage--;
        }
    }

    handleNext() {
        if (this.currentPage < this.totalPages) {
            this.currentPage++;
        }
    }

    handlePageClick(event) {
        const pageNum = parseInt(event.currentTarget.dataset.page, 10);
        if (pageNum >= 1 && pageNum <= this.totalPages) {
            this.currentPage = pageNum;
        }
    }

    mapDevice(device) {
        return {
            ...device,
            assignedClass: device.assignedTo === 'Unassigned' ? 'assigned-text-unassigned' : 'assigned-text'
        };
    }
    createCaseCall(event){
        const target = event.currentTarget;
        const assignedId = target.dataset.assignedid;
        const serial = target.dataset.serial;
        const assignedName = target.dataset.assignedname || '';

        const navState = {
            c__customerId: assignedId,
            c__deviceSerial: serial,
            c__assignedToName: assignedName
        };

        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Create_Case__c'
            },
            state: navState
        });
    }
}