import { LightningElement, track } from 'lwc';
import getAllPartnerAccounts from '@salesforce/apex/PartnerModuleAccessController.getAllPartnerAccounts';
import getModules from '@salesforce/apex/PartnerModuleAccessController.getModules';
import saveModuleAccess from '@salesforce/apex/PartnerModuleAccessController.saveModuleAccess';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class PartnerModuleAccessManager extends LightningElement {

    // ─── State ──────────────────────────────────────────────────────────
    @track allPartners = [];
    @track expandedAccountId = null;
    isPageLoading = true;
    isSaving = false;
    filterTerm = '';

    // ─── Lifecycle ──────────────────────────────────────────────────────

    connectedCallback() {
        this.loadPartners();
    }

    // ─── Computed Properties ────────────────────────────────────────────

    get partnerCount() {
        return this.allPartners.length;
    }

    get filteredPartners() {
        const term = this.filterTerm.toLowerCase();
        const filtered = term
            ? this.allPartners.filter(p =>
                p.name.toLowerCase().includes(term) ||
                (p.accountType && p.accountType.toLowerCase().includes(term)) ||
                (p.industry && p.industry.toLowerCase().includes(term)) ||
                (p.accountNumber && p.accountNumber.toLowerCase().includes(term))
            )
            : this.allPartners;

        return filtered.map(p => {
            const isExpanded = p.accountId === this.expandedAccountId;
            const pct = p.totalModuleCount > 0 ? (p.enabledModuleCount / p.totalModuleCount) * 100 : 0;

            return {
                ...p,
                isExpanded,
                expandedKey: p.accountId + '-expanded',
                chevronIcon: isExpanded ? 'utility:chevrondown' : 'utility:chevronright',
                rowClass: isExpanded ? 'partner-row partner-row-expanded' : 'partner-row',
                accessPercentage: pct,
                accessBarStyle: `width: ${pct}%;`,
                modules: p.modules || [],
                standardModules: p.modules ? p.modules.filter(m => m.apiName !== 'auto_approval').map(mod => ({
                    ...mod,
                    cardClass: mod.enabled ? 'module-item module-item-enabled' : 'module-item module-item-disabled'
                })) : [],
                showAutoApproval: p.accountType !== 'End User' && p.modules && p.modules.some(m => m.apiName === 'auto_approval'),
                autoApprovalModule: p.modules ? p.modules.find(m => m.apiName === 'auto_approval') : null
            };
        });
    }

    get filteredCount() {
        return this.filteredPartners.length;
    }

    // ─── Data Loading ───────────────────────────────────────────────────

    async loadPartners() {
        this.isPageLoading = true;
        try {
            this.allPartners = await getAllPartnerAccounts();
        } catch (error) {
            this.showToast('Error', this.reduceErrors(error), 'error');
        } finally {
            this.isPageLoading = false;
        }
    }

    handleRefresh() {
        this.expandedAccountId = null;
        this.loadPartners();
    }

    handleFilterChange(event) {
        this.filterTerm = event.target.value;
    }

    // ─── Accordion Logic ───────────────────────────────────────────────

    async handleRowClick(event) {
        const accountId = event.currentTarget.dataset.id;
        
        if (this.expandedAccountId === accountId) {
            this.expandedAccountId = null;
            return;
        }

        this.expandedAccountId = accountId;
        const partner = this.allPartners.find(p => p.accountId === accountId);
        if (partner && !partner.modules) {
            await this.loadModulesForPartner(accountId);
        }
    }

    async loadModulesForPartner(accountId) {
        this.allPartners = this.allPartners.map(p => 
            p.accountId === accountId ? { ...p, isLoadingModules: true } : p
        );

        try {
            const result = await getModules({ accountId });
            this.allPartners = this.allPartners.map(p => {
                if (p.accountId === accountId) {
                    return {
                        ...p,
                        modules: result,
                        isLoadingModules: false,
                        enabledModuleCount: result.filter(m => m.enabled).length
                    };
                }
                return p;
            });
        } catch (error) {
            this.showToast('Error', this.reduceErrors(error), 'error');
            this.allPartners = this.allPartners.map(p => 
                p.accountId === accountId ? { ...p, isLoadingModules: false, modules: [] } : p
            );
        }
    }

    // ─── Actions ───────────────────────────────────────────────────────

    handleToggle(event) {
        const accountId = event.target.dataset.accountId;
        const moduleId = event.target.dataset.moduleId;
        const isChecked = event.target.checked;

        this.allPartners = this.allPartners.map(p => {
            if (p.accountId === accountId && p.modules) {
                const updatedModules = p.modules.map(m => 
                    m.moduleId === moduleId ? { ...m, enabled: isChecked } : m
                );
                return {
                    ...p,
                    modules: updatedModules,
                    enabledModuleCount: updatedModules.filter(m => m.enabled).length
                };
            }
            return p;
        });
    }

    handleEnableAll(event) {
        event.stopPropagation();
        this._batchToggle(event.target.dataset.id, true);
    }

    handleDisableAll(event) {
        event.stopPropagation();
        this._batchToggle(event.target.dataset.id, false);
    }

    _batchToggle(accountId, enabled) {
        this.allPartners = this.allPartners.map(p => {
            if (p.accountId === accountId && p.modules) {
                const updatedModules = p.modules.map(m => 
                    m.apiName === 'auto_approval' ? m : { ...m, enabled }
                );
                return {
                    ...p,
                    modules: updatedModules,
                    enabledModuleCount: updatedModules.filter(m => m.enabled).length
                };
            }
            return p;
        });
    }

    async handleSave(event) {
        event.stopPropagation();
        const accountId = event.target.dataset.id;
        const partner = this.allPartners.find(p => p.accountId === accountId);
        if (!partner) return;

        this.isSaving = true;
        try {
            await saveModuleAccess({
                accountId,
                jsonModules: JSON.stringify(partner.modules)
            });
            this.showToast('Success', `Configuration saved for ${partner.name}`, 'success');
            await this.loadModulesForPartner(accountId);
        } catch (error) {
            this.showToast('Error', this.reduceErrors(error), 'error');
        } finally {
            this.isSaving = false;
        }
    }

    // ─── Utilities ─────────────────────────────────────────────────────

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }

    reduceErrors(error) {
        if (typeof error === 'string') return error;
        if (error?.body?.message) return error.body.message;
        return 'An unknown error occurred.';
    }
}