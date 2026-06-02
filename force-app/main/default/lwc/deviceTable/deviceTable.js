import { LightningElement, track, wire } from 'lwc';
import getAllDevices from '@salesforce/apex/PartnerPortalDeviceController.getAllDevices';

export default class DeviceTable extends LightningElement {
    @track devices = [];
    @track isLoading = true;
    @track searchKey = '';

    @wire(getAllDevices)
    wiredDevices({ error, data }) {
        this.isLoading = false;
        if (data) {
            this.devices = data;
        } else if (error) {
            console.error('Error fetching devices:', error);
            this.devices = [];
        }
    }

    handleSearch(event) {
        this.searchKey = event.target.value.toLowerCase();
    }

    get filteredDevices() {
        if (!this.searchKey) {
            return this.devices.map(device => this.mapDevice(device));
        }
        return this.devices
            .filter(device => 
                (device.serial && device.serial.toLowerCase().includes(this.searchKey)) ||
                (device.type && device.type.toLowerCase().includes(this.searchKey)) ||
                (device.assignedTo && device.assignedTo.toLowerCase().includes(this.searchKey))
            )
            .map(device => this.mapDevice(device));
    }

    get hasDevices() {
        return this.devices && this.devices.length > 0;
    }

    mapDevice(device) {
        return {
            ...device,
            assignedClass: device.assignedTo === 'Unassigned' ? 'assigned-text-unassigned' : 'assigned-text'
        };
    }
}
