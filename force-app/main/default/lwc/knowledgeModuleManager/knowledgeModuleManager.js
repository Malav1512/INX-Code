import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import saveModule from '@salesforce/apex/CMSModuleController.saveModule';
import deleteModule from '@salesforce/apex/CMSModuleController.deleteModule';
import reorderModules from '@salesforce/apex/CMSModuleController.reorderModules';

// Static resources for custom module icons
import kbFeatureIcon from '@salesforce/resourceUrl/kb_feature_icon';
import kbVideoIcon from '@salesforce/resourceUrl/kb_video_icon';
import kbFaqIcon from '@salesforce/resourceUrl/kb_faq_icon';
import kbDownloadIcon from '@salesforce/resourceUrl/kb_download_icon';
import kbPolicyIcon from '@salesforce/resourceUrl/kb_policy_icon';
import kbManualIcon from '@salesforce/resourceUrl/kb_manual_icon';

export default class KnowledgeModuleManager extends LightningElement {
    @api modules = [];

    @track isModalOpen = false;
    @track isSaving = false;
    @track modalData = {};
    @track isEditMode = false;
    @track dragStartIndex = null;

    get orderedModules() {
        return [...this.modules]
            .sort((a, b) => (a.Sequence__c || 0) - (b.Sequence__c || 0))
            .map(mod => {
                const isActive = mod.Active__c;
                
                let customIconUrl = '';
                let isCustomIcon = false;

                if (mod.API_Name__c === 'feature-descriptions') {
                    customIconUrl = kbFeatureIcon;
                    isCustomIcon = true;
                } else if (mod.API_Name__c === 'videos') {
                    customIconUrl = kbVideoIcon;
                    isCustomIcon = true;
                } else if (mod.API_Name__c === 'faqs') {
                    customIconUrl = kbFaqIcon;
                    isCustomIcon = true;
                } else if (mod.API_Name__c === 'downloads') {
                    customIconUrl = kbDownloadIcon;
                    isCustomIcon = true;
                } else if (mod.API_Name__c === 'policies') {
                    customIconUrl = kbPolicyIcon;
                    isCustomIcon = true;
                } else if (mod.API_Name__c === 'user-manual') {
                    customIconUrl = kbManualIcon;
                    isCustomIcon = true;
                }

                return {
                    ...mod,
                    cardClass: isActive ? 'module-card active-card' : 'module-card inactive-card',
                    iconCircleClass: `icon-circle ${mod.Icon_Color__c || 'icon-orange'}`,
                    isCustomIcon: isCustomIcon,
                    customIconUrl: customIconUrl
                };
            });
    }

    get modalIsCustomIcon() {
        return ['feature-descriptions', 'videos', 'faqs', 'downloads', 'policies', 'user-manual'].includes(this.modalData.Layout_Type__c);
    }

    get modalCustomIconUrl() {
        const layout = this.modalData.Layout_Type__c;
        if (layout === 'feature-descriptions') return kbFeatureIcon;
        if (layout === 'videos') return kbVideoIcon;
        if (layout === 'faqs') return kbFaqIcon;
        if (layout === 'downloads') return kbDownloadIcon;
        if (layout === 'policies') return kbPolicyIcon;
        if (layout === 'user-manual') return kbManualIcon;
        return '';
    }

    get modalTitle() {
        return this.isEditMode ? 'Edit Module' : 'Create Module';
    }

    get iconOptions() {
        return [
            { label: 'Description (utility:description)', value: 'utility:description' },
            { label: 'Video (utility:video)', value: 'utility:video' },
            { label: 'Question (utility:question)', value: 'utility:question' },
            { label: 'Download (utility:download)', value: 'utility:download' },
            { label: 'Shield (utility:shield)', value: 'utility:shield' },
            { label: 'Notebook (utility:notebook)', value: 'utility:notebook' }
        ];
    }

    get iconColorOptions() {
        return [
            { label: 'Orange', value: 'icon-orange' },
            { label: 'Blue', value: 'icon-blue' },
            { label: 'Purple', value: 'icon-purple' },
            { label: 'Green', value: 'icon-green' },
            { label: 'Red', value: 'icon-red' },
            { label: 'Teal', value: 'icon-teal' }
        ];
    }

    get themeColorOptions() {
        return [
            { label: 'Orange', value: 'orange' },
            { label: 'Blue', value: 'blue' },
            { label: 'Purple', value: 'purple' },
            { label: 'Green', value: 'green' },
            { label: 'Red', value: 'red' },
            { label: 'Teal', value: 'teal' }
        ];
    }

    get layoutTypeOptions() {
        return [
            { label: 'Feature Descriptions', value: 'feature-descriptions' },
            { label: 'Videos', value: 'videos' },
            { label: 'FAQs', value: 'faqs' },
            { label: 'Downloads', value: 'downloads' },
            { label: 'Policies', value: 'policies' },
            { label: 'User Manual', value: 'user-manual' }
        ];
    }

    get visibilityRoleOptions() {
        return [
            { label: 'All', value: 'All' },
            { label: 'Admin', value: 'Admin' },
            { label: 'Partner', value: 'Partner' },
            { label: 'ACM Partner', value: 'ACM partner' }
        ];
    }

    // Drag and Drop Handlers
    handleDragStart(event) {
        this.dragStartIndex = event.currentTarget.dataset.index;
        event.currentTarget.classList.add('dragging');
        event.dataTransfer.effectAllowed = 'move';
        event.dataTransfer.setData('text/plain', event.currentTarget.dataset.id);
    }

    handleDragEnd(event) {
        event.currentTarget.classList.remove('dragging');
    }

    handleDragOver(event) {
        event.preventDefault();
        event.dataTransfer.dropEffect = 'move';
    }

    handleDrop(event) {
        event.preventDefault();
        const draggedId = event.dataTransfer.getData('text/plain');
        const dropCard = event.target.closest('[draggable="true"]');
        if (!dropCard) return;
        
        const dropIndex = dropCard.dataset.index;
        if (this.dragStartIndex === null || this.dragStartIndex === dropIndex) return;

        let list = [...this.orderedModules];
        const draggedItem = list.splice(this.dragStartIndex, 1)[0];
        list.splice(dropIndex, 0, draggedItem);

        const orderedIds = list.map(item => item.Id);
        
        // Optimistic UI Update
        this.dispatchEvent(new CustomEvent('reorder', {
            detail: list
        }));

        reorderModules({ orderedIds })
            .then(() => {
                this.showToast('Success', 'Module order updated', 'success');
                this.dispatchEvent(new CustomEvent('refresh'));
            })
            .catch(error => {
                this.showToast('Error', 'Failed to update order: ' + error.body.message, 'error');
                this.dispatchEvent(new CustomEvent('refresh'));
            });
    }

    // Active Toggle Handler
    handleActiveToggle(event) {
        const moduleId = event.target.dataset.id;
        const isActive = event.target.checked;
        const originalModule = this.modules.find(m => m.Id === moduleId);
        
        if (originalModule) {
            const updatedModule = { ...originalModule, Active__c: isActive };
            saveModule({ module: updatedModule })
                .then(() => {
                    this.showToast('Success', `${updatedModule.Name} active status updated`, 'success');
                    this.dispatchEvent(new CustomEvent('refresh'));
                })
                .catch(error => {
                    this.showToast('Error', 'Failed to update status: ' + error.body.message, 'error');
                    event.target.checked = !isActive; // revert UI
                });
        }
    }

    // Modal Action Handlers
    handleNewModule() {
        this.isEditMode = false;
        this.modalData = {
            Name: '',
            API_Name: '',
            Subtitle__c: '',
            Description__c: '',
            Icon__c: 'utility:description',
            Icon_Color__c: 'icon-orange',
            Theme_Color__c: 'orange',
            Layout_Type__c: 'feature-descriptions',
            Visibility_Role__c: 'All',
            Active__c: true,
            Sequence__c: this.modules.length + 1
        };
        this.isModalOpen = true;
    }

    handleEditModule(event) {
        this.isEditMode = true;
        const moduleId = event.target.dataset.id;
        const originalModule = this.modules.find(m => m.Id === moduleId);
        if (originalModule) {
            this.modalData = { ...originalModule };
            this.isModalOpen = true;
        }
    }

    handleDeleteModule(event) {
        const moduleId = event.target.dataset.id;
        const originalModule = this.modules.find(m => m.Id === moduleId);
        
        if (confirm(`Are you sure you want to delete module "${originalModule.Name}"? This will delete the module definition.`)) {
            deleteModule({ moduleId })
                .then(() => {
                    this.showToast('Success', 'Module deleted successfully', 'success');
                    this.dispatchEvent(new CustomEvent('refresh'));
                })
                .catch(error => {
                    this.showToast('Error', 'Failed to delete module: ' + error.body.message, 'error');
                });
        }
    }

    handleInputChange(event) {
        const field = event.target.dataset.field;
        this.modalData = { ...this.modalData, [field]: event.target.value };
    }

    closeModal() {
        this.isModalOpen = false;
    }

    handleSave() {
        const allValid = [
            ...this.template.querySelectorAll('lightning-input'),
            ...this.template.querySelectorAll('lightning-textarea'),
            ...this.template.querySelectorAll('lightning-combobox')
        ].reduce((validSoFar, inputCmp) => {
            inputCmp.reportValidity();
            return validSoFar && inputCmp.checkValidity();
        }, true);

        if (!allValid) {
            this.showToast('Warning', 'Please fill in all required fields.', 'warning');
            return;
        }

        this.isSaving = true;
        saveModule({ module: this.modalData })
            .then(() => {
                this.showToast('Success', 'Module saved successfully', 'success');
                this.isModalOpen = false;
                this.isSaving = false;
                this.dispatchEvent(new CustomEvent('refresh'));
            })
            .catch(error => {
                this.showToast('Error', 'Failed to save module: ' + error.body.message, 'error');
                this.isSaving = false;
            });
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}
